#!/usr/bin/env python3
"""
LOC-06: Highfield (Machipisa, Harare) Chibwe Council House & Workshop Yard — Photorealistic PBR Blender 3.4.1 Builder
Exports:  highfield_chibwe_yard.glb
Preview:  preview_loc06_highfield_chibwe_yard.png (1280x720 Cycles CPU, no OIDN)

Uses NO-SIGN-IN Poly Haven CC0 PBR texture maps, HDRI, and CC0 photogrammetry 3D models
from https://api.polyhaven.com, grounded in real Old Highfield / Machipisa Harare council
house reference photos (cream plaster + face-brick dado & quoins, enclosed burglar-bar
veranda, corrugated roof, brick walkway, red-earth yard, durawall & chainlink perimeter,
potted greenery, and Chibwe's workshop carport bay).
"""

import argparse
import json
import math
import os
import random
import subprocess
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector
from PIL import Image, ImageDraw, ImageFont

UA = "Mozilla/5.0 (compatible; Google-Agent; +https://developers.google.com/crawling/docs/crawlers-fetchers/google-agent)"
DEFAULT_CACHE = "/working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d/intermediate/pbr_cache_loc06"
DEFAULT_OUT = "/working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d/output/loc06/highfield_chibwe_yard.glb"
DEFAULT_PREVIEW = "/working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d/output/loc06/preview_loc06_highfield_chibwe_yard.png"

POLYHAVEN_HDRI = "kloofendal_48d_partly_cloudy"

POLYHAVEN_TEXTURES = [
    "red_dirt_mud_01",
    "beige_wall_001",
    "brick_wall_001",
    "corrugated_iron",
    "rusty_corrugated_iron",
    "chipped_concrete",
    "red_brick_pavers",
    "metal_plate_02",
    "dark_wooden_planks",
    "burned_ground_01",
]

POLYHAVEN_MODELS = [
    "potted_plant_01",
    "potted_plant_02",
    "potted_plant_04",
    "anthurium_botany_01",
    "fern_02",
    "shrub_01",
    "shrub_02",
    "metal_tool_chest",
    "metal_toolbox",
    "bench_vice_01",
    "old_tyre",
    "rusted_wheel_rim_01",
    "metal_jerrycan",
    "plastic_jerrycan",
    "wooden_ladder",
    "steel_frame_shelves_01",
    "Barrel_02",
    "watering_can_metal_01",
    "garden_hose_wall_mounted_01",
    "painted_wooden_bench",
    "plastic_monobloc_chair_01",
]


def parse_args() -> argparse.Namespace:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    parser = argparse.ArgumentParser(description="Build photorealistic Highfield Chibwe Yard GLB + Cycles Preview")
    parser.add_argument("--out", default=DEFAULT_OUT)
    parser.add_argument("--preview", default=DEFAULT_PREVIEW)
    parser.add_argument("--cache", default=DEFAULT_CACHE)
    parser.add_argument("--samples", type=int, default=32)
    parser.add_argument("--skip-render", action="store_true")
    parser.add_argument("--skip-export", action="store_true")
    return parser.parse_args(argv)


# ---------------------------------------------------------------------------
# Poly Haven Download & Cache (NO-SIGN-IN api.polyhaven.com)
# ---------------------------------------------------------------------------
def fetch_json(url: str) -> dict:
    out = subprocess.check_output(["curl", "-fsSL", "--retry", "4", "--retry-delay", "1", "-A", UA, url])
    return json.loads(out.decode("utf-8"))


def download_file(url: str, dst: str) -> None:
    if os.path.exists(dst) and os.path.getsize(dst) > 0:
        return
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    tmp = dst + ".tmp"
    subprocess.run(["curl", "-fsSL", "--retry", "4", "--retry-delay", "1", "-A", UA, "-o", tmp, url], check=True)
    os.replace(tmp, dst)


def ensure_polyhaven_assets(cache_dir: str) -> dict:
    os.makedirs(cache_dir, exist_ok=True)
    resolved = {"hdri": None, "textures": {}, "models": {}}

    # HDRI
    hdir = os.path.join(cache_dir, "hdris", POLYHAVEN_HDRI)
    hmeta = os.path.join(hdir, "_meta.json")
    if os.path.exists(hmeta):
        with open(hmeta) as f:
            hd = json.load(f)
    else:
        hd = fetch_json(f"https://api.polyhaven.com/files/{POLYHAVEN_HDRI}")
        os.makedirs(hdir, exist_ok=True)
        with open(hmeta, "w") as f:
            json.dump(hd, f)
    hinfo = hd["hdri"]["1k"].get("hdr") or hd["hdri"]["1k"].get("exr")
    hdst = os.path.join(hdir, os.path.basename(hinfo["url"]))
    download_file(hinfo["url"], hdst)
    resolved["hdri"] = hdst

    # Textures
    for t in POLYHAVEN_TEXTURES:
        tdir = os.path.join(cache_dir, "textures", t)
        tmeta = os.path.join(tdir, "_meta.json")
        if os.path.exists(tmeta):
            with open(tmeta) as f:
                td = json.load(f)
        else:
            td = fetch_json(f"https://api.polyhaven.com/files/{t}")
            os.makedirs(tdir, exist_ok=True)
            with open(tmeta, "w") as f:
                json.dump(td, f)
        maps = {}
        for channel, key in [("diff", "Diffuse"), ("rough", "Rough"), ("nor", "nor_gl"), ("arm", "arm")]:
            if key in td and "1k" in td[key]:
                fmt_dict = td[key]["1k"]
                finfo = fmt_dict.get("jpg") or fmt_dict.get("png") or next(iter(fmt_dict.values()))
                dst = os.path.join(tdir, os.path.basename(finfo["url"]))
                download_file(finfo["url"], dst)
                maps[channel] = dst
        resolved["textures"][t] = maps

    # Models
    for m in POLYHAVEN_MODELS:
        mdir = os.path.join(cache_dir, "models", m)
        mmeta = os.path.join(mdir, "_meta.json")
        if os.path.exists(mmeta):
            with open(mmeta) as f:
                md = json.load(f)
        else:
            md = fetch_json(f"https://api.polyhaven.com/files/{m}")
            os.makedirs(mdir, exist_ok=True)
            with open(mmeta, "w") as f:
                json.dump(md, f)
        ginfo = md["gltf"]["1k"]["gltf"]
        main_dst = os.path.join(mdir, os.path.basename(ginfo["url"]))
        download_file(ginfo["url"], main_dst)
        for rel_path, inc in ginfo.get("include", {}).items():
            download_file(inc["url"], os.path.join(mdir, rel_path))
        resolved["models"][m] = main_dst

    return resolved


# ---------------------------------------------------------------------------
# Procedural Signage Textures (PIL)
# ---------------------------------------------------------------------------
def load_font(size: int, bold: bool = True):
    candidates = [
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf" if bold else "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
        "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf",
    ]
    for p in candidates:
        if os.path.exists(p):
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()


def generate_sign_textures(cache_dir: str) -> dict:
    sdir = os.path.join(cache_dir, "signs_highfield")
    os.makedirs(sdir, exist_ok=True)
    paths = {}
    rng = random.Random(77)

    # 1. House Plaque ("2418 MACHIPISA • HIGHFIELD")
    p_house = os.path.join(sdir, "highfield_plaque.png")
    W, H = 512, 224
    im = Image.new("RGB", (W, H), (26, 48, 86))
    d = ImageDraw.Draw(im)
    d.rectangle([10, 10, W - 10, H - 10], outline=(235, 232, 222), width=6)
    f1 = load_font(76, True)
    f2 = load_font(30, True)
    t1, t2 = "2418", "MACHIPISA • HIGHFIELD"
    b1 = d.textbbox((0, 0), t1, font=f1)
    d.text(((W - (b1[2] - b1[0])) // 2, 32), t1, font=f1, fill=(246, 244, 236))
    b2 = d.textbbox((0, 0), t2, font=f2)
    d.text(((W - (b2[2] - b2[0])) // 2, 140), t2, font=f2, fill=(224, 210, 162))
    im.save(p_house)
    paths["house_plaque"] = p_house

    # 2. Chibwe Workshop Carport Sign ("CHIBWE AUTO & WELDING")
    p_shop = os.path.join(sdir, "chibwe_workshop_sign.png")
    Ws, Hs = 1024, 256
    im2 = Image.new("RGB", (Ws, Hs), (226, 184, 52))
    d2 = ImageDraw.Draw(im2)
    d2.rectangle([10, 10, Ws - 10, Hs - 10], outline=(28, 34, 42), width=12)
    for _ in range(140):
        x = rng.randint(14, Ws - 14)
        d2.line([(x, 14), (x, rng.randint(45, 160))], fill=(198, 158, 42), width=2)
    fs1 = load_font(72, True)
    fs2 = load_font(38, True)
    s1 = "CHIBWE AUTO & WELDING"
    s2 = "PANEL BEATING • MOTOR REPAIRS • HIGHFIELD"
    bs1 = d2.textbbox((0, 0), s1, font=fs1)
    d2.text(((Ws - (bs1[2] - bs1[0])) // 2, 42), s1, font=fs1, fill=(24, 28, 34))
    bs2 = d2.textbbox((0, 0), s2, font=fs2)
    d2.text(((Ws - (bs2[2] - bs2[0])) // 2, 154), s2, font=fs2, fill=(142, 34, 22))
    im2.save(p_shop)
    paths["workshop_sign"] = p_shop
    return paths


# ---------------------------------------------------------------------------
# Material & Geometry Helpers
# ---------------------------------------------------------------------------
def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_pbr_material(name: str, maps: dict, scale=(1.0, 1.0, 1.0), tint=None, rough_mult=1.0, metal=0.0, bump_strength=0.45):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Metallic"].default_value = metal
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (scale[0], scale[1], scale[2] if len(scale) > 2 else 1.0)
    nt.links.new(tc.outputs["UV"], mp.inputs["Vector"])

    if "diff" in maps:
        img_d = bpy.data.images.load(maps["diff"], check_existing=True)
        tex_d = nt.nodes.new("ShaderNodeTexImage")
        tex_d.image = img_d
        nt.links.new(mp.outputs["Vector"], tex_d.inputs["Vector"])
        if tint is not None:
            mix = nt.nodes.new("ShaderNodeMixRGB")
            mix.blend_type = "MULTIPLY"
            mix.inputs["Fac"].default_value = 0.35
            mix.inputs["Color2"].default_value = (*tint, 1.0)
            nt.links.new(tex_d.outputs["Color"], mix.inputs["Color1"])
            nt.links.new(mix.outputs["Color"], bsdf.inputs["Base Color"])
        else:
            nt.links.new(tex_d.outputs["Color"], bsdf.inputs["Base Color"])

    if "rough" in maps:
        img_r = bpy.data.images.load(maps["rough"], check_existing=True)
        img_r.colorspace_settings.name = "Non-Color"
        tex_r = nt.nodes.new("ShaderNodeTexImage")
        tex_r.image = img_r
        nt.links.new(mp.outputs["Vector"], tex_r.inputs["Vector"])
        if abs(rough_mult - 1.0) > 0.01:
            mn = nt.nodes.new("ShaderNodeMath")
            mn.operation = "MULTIPLY"
            mn.use_clamp = True
            mn.inputs[1].default_value = rough_mult
            nt.links.new(tex_r.outputs["Color"], mn.inputs[0])
            nt.links.new(mn.outputs["Value"], bsdf.inputs["Roughness"])
        else:
            nt.links.new(tex_r.outputs["Color"], bsdf.inputs["Roughness"])
    elif "arm" in maps:
        img_a = bpy.data.images.load(maps["arm"], check_existing=True)
        img_a.colorspace_settings.name = "Non-Color"
        tex_a = nt.nodes.new("ShaderNodeTexImage")
        tex_a.image = img_a
        nt.links.new(mp.outputs["Vector"], tex_a.inputs["Vector"])
        sep = nt.nodes.new("ShaderNodeSeparateColor")
        nt.links.new(tex_a.outputs["Color"], sep.inputs["Color"])
        nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])

    if "nor" in maps:
        img_n = bpy.data.images.load(maps["nor"], check_existing=True)
        img_n.colorspace_settings.name = "Non-Color"
        tex_n = nt.nodes.new("ShaderNodeTexImage")
        tex_n.image = img_n
        nt.links.new(mp.outputs["Vector"], tex_n.inputs["Vector"])
        nmap = nt.nodes.new("ShaderNodeNormalMap")
        nmap.inputs["Strength"].default_value = bump_strength
        nt.links.new(tex_n.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

    return mat


def make_image_sign_material(name: str, image_path: str, roughness=0.42, metallic=0.10):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(image_path, check_existing=True)
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def make_simple_pbr_material(name: str, color, roughness=0.45, metallic=0.0, ior=1.45, trans=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["IOR"].default_value = ior
    if trans > 0:
        bsdf.inputs["Transmission"].default_value = trans
    return mat


def box_uv_project(obj, scale=1.0):
    me = obj.data
    bm = bmesh.new()
    bm.from_mesh(me)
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
    bm.to_mesh(me)
    bm.free()


def add_beveled_box(name, size, loc, rot=(0, 0, 0), mat=None, bevel_w=0.015, uv_scale=0.5, coll=None):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= size[0]
        v.co.y *= size[1]
        v.co.z *= size[2]
    if bevel_w > 0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=min(bevel_w, min(size) * 0.25), segments=2, affect="EDGES")
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(name, me)
    obj.location = loc
    obj.rotation_euler = rot
    (coll or bpy.context.scene.collection).objects.link(obj)
    if mat:
        obj.data.materials.append(mat)
    box_uv_project(obj, scale=uv_scale)
    return obj


def add_cylinder(name, radius, depth, loc, rot=(0, 0, 0), segs=16, mat=None, uv_scale=0.6, coll=None):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=radius, radius2=radius, depth=depth)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(name, me)
    obj.location = loc
    obj.rotation_euler = rot
    (coll or bpy.context.scene.collection).objects.link(obj)
    if mat:
        obj.data.materials.append(mat)
    box_uv_project(obj, scale=uv_scale)
    return obj


def add_corrugated_roof_sheet(name, width, depth, loc, tilt_x=0.0, tilt_y=0.0, amp=0.022, pitch=0.115, thickness=0.008, mat=None, coll=None):
    bm = bmesh.new()
    nx = max(48, int(width / (pitch / 6.0)))
    ny = 10
    top_grid, bot_grid = [], []
    for iy in range(ny + 1):
        y = -depth / 2.0 + (depth * iy / ny)
        rt, rb = [], []
        for ix in range(nx + 1):
            x = -width / 2.0 + (width * ix / nx)
            z = amp * math.sin(2.0 * math.pi * x / pitch)
            rt.append(bm.verts.new((x, y, z + thickness / 2.0)))
            rb.append(bm.verts.new((x, y, z - thickness / 2.0)))
        top_grid.append(rt)
        bot_grid.append(rb)
    for iy in range(ny):
        for ix in range(nx):
            bm.faces.new((top_grid[iy][ix], top_grid[iy][ix + 1], top_grid[iy + 1][ix + 1], top_grid[iy + 1][ix]))
            bm.faces.new((bot_grid[iy][ix], bot_grid[iy + 1][ix], bot_grid[iy + 1][ix + 1], bot_grid[iy][ix + 1]))
    for ix in range(nx):
        bm.faces.new((bot_grid[0][ix], bot_grid[0][ix + 1], top_grid[0][ix + 1], top_grid[0][ix]))
        bm.faces.new((top_grid[ny][ix], top_grid[ny][ix + 1], bot_grid[ny][ix + 1], bot_grid[ny][ix]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    obj = bpy.data.objects.new(name, me)
    obj.location = loc
    obj.rotation_euler = (tilt_x, tilt_y, 0.0)
    (coll or bpy.context.scene.collection).objects.link(obj)
    if mat:
        obj.data.materials.append(mat)
    box_uv_project(obj, scale=0.45)
    return obj


def add_sign_panel(name, width, height, depth, loc, rot, mat_front, mat_frame, coll=None):
    add_beveled_box(f"{name}_Frame", (width + 0.04, depth, height + 0.04), loc, rot=rot, mat=mat_frame, bevel_w=0.008, coll=coll)
    bm = bmesh.new()
    hw, hh = width / 2.0, height / 2.0
    v0 = bm.verts.new((-hw, -depth / 2.0 - 0.004, -hh))
    v1 = bm.verts.new((hw, -depth / 2.0 - 0.004, -hh))
    v2 = bm.verts.new((hw, -depth / 2.0 - 0.004, hh))
    v3 = bm.verts.new((-hw, -depth / 2.0 - 0.004, hh))
    f = bm.faces.new((v0, v1, v2, v3))
    uv_layer = bm.loops.layers.uv.verify()
    for loop, uv in zip(f.loops, ((0, 0), (1, 0), (1, 1), (0, 1))):
        loop[uv_layer].uv = uv
    me = bpy.data.meshes.new(f"{name}_Face")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(f"{name}_Face", me)
    obj.location = loc
    obj.rotation_euler = rot
    (coll or bpy.context.scene.collection).objects.link(obj)
    obj.data.materials.append(mat_front)
    return obj


# ---------------------------------------------------------------------------
# Poly Haven glTF Model Library
# ---------------------------------------------------------------------------
class ModelLibrary:
    def __init__(self, model_paths: dict):
        self.model_paths = model_paths
        self.templates = {}

    def _load_template(self, key: str):
        if key in self.templates:
            return self.templates[key]
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=self.model_paths[key])
        imported = [o for o in bpy.data.objects if o not in before]
        meshes = [o for o in imported if o.type == "MESH"]
        bpy.context.view_layer.update()
        min_v = Vector((1e9, 1e9, 1e9))
        max_v = Vector((-1e9, -1e9, -1e9))
        for m in meshes:
            for corner in m.bound_box:
                wc = m.matrix_world @ Vector(corner)
                min_v.x = min(min_v.x, wc.x)
                min_v.y = min(min_v.y, wc.y)
                min_v.z = min(min_v.z, wc.z)
                max_v.x = max(max_v.x, wc.x)
                max_v.y = max(max_v.y, wc.y)
                max_v.z = max(max_v.z, wc.z)
        center_xy = Vector(((min_v.x + max_v.x) * 0.5, (min_v.y + max_v.y) * 0.5, min_v.z))
        root = bpy.data.objects.new(f"_tpl_{key}", None)
        bpy.context.scene.collection.objects.link(root)
        baked = []
        for o in imported:
            if o.type == "MESH":
                mw = o.matrix_world.copy()
                o.parent = None
                o.matrix_world = Matrix.Translation(-center_xy) @ mw
                o.parent = root
                baked.append(o)
            else:
                bpy.data.objects.remove(o, do_unlink=True)
        tpl_coll = bpy.data.collections.get("_Templates")
        if tpl_coll is None:
            tpl_coll = bpy.data.collections.new("_Templates")
        for o in [root] + baked:
            for c in list(o.users_collection):
                c.objects.unlink(o)
            tpl_coll.objects.link(o)
        size = max_v - min_v
        self.templates[key] = (root, baked, size)
        return self.templates[key]

    def place(self, key: str, name: str, loc, rot_z=0.0, scale=1.0, target_height=None, coll=None):
        root, meshes, size = self._load_template(key)
        s = scale
        if target_height is not None and size.z > 1e-4:
            s = target_height / size.z
        inst_root = bpy.data.objects.new(name, None)
        inst_root.location = loc
        inst_root.rotation_euler = (0.0, 0.0, rot_z)
        inst_root.scale = (s, s, s)
        target_coll = coll or bpy.context.scene.collection
        target_coll.objects.link(inst_root)
        for idx, m in enumerate(meshes):
            dup = m.copy()
            dup.name = f"{name}_m{idx}"
            dup.parent = inst_root
            dup.matrix_parent_inverse = Matrix.Identity(4)
            target_coll.objects.link(dup)
        return inst_root, size * s


# ---------------------------------------------------------------------------
# Architectural Sub-Assemblies (Windows, Burglar Bars, Durawall, Chainlink)
# ---------------------------------------------------------------------------
def add_steel_casement_window(name, loc, width, height, mats, coll, rot_z=0.0):
    root = bpy.data.objects.new(name, None)
    root.location = loc
    root.rotation_euler = (0.0, 0.0, rot_z)
    coll.objects.link(root)

    def link(o):
        o.parent = root
        return o

    # Dark concrete/slate sill
    link(add_beveled_box(f"{name}_Sill", (width + 0.14, 0.24, 0.065), (0.0, -0.04, -height / 2.0 - 0.03), mat=mats["dark_sill"], bevel_w=0.01, coll=coll))
    # Outer white steel frame
    ft = 0.045
    link(add_beveled_box(f"{name}_Top", (width, 0.08, ft), (0.0, 0.0, height / 2.0 - ft / 2.0), mat=mats["white_paint"], bevel_w=0.005, coll=coll))
    link(add_beveled_box(f"{name}_Bot", (width, 0.08, ft), (0.0, 0.0, -height / 2.0 + ft / 2.0), mat=mats["white_paint"], bevel_w=0.005, coll=coll))
    for sx in (-width / 2.0 + ft / 2.0, width / 2.0 - ft / 2.0):
        link(add_beveled_box(f"{name}_Side_{sx:.2f}", (ft, 0.08, height), (sx, 0.0, 0.0), mat=mats["white_paint"], bevel_w=0.005, coll=coll))
    # Mullions (3 vertical columns x 3 horizontal rows — authentic Highfield steel casement!)
    for mx in (-width / 6.0, width / 6.0):
        link(add_beveled_box(f"{name}_VMul_{mx:.2f}", (0.026, 0.06, height - ft), (mx, 0.0, 0.0), mat=mats["white_paint"], bevel_w=0.003, coll=coll))
    for mz in (-height / 6.0, height / 6.0):
        link(add_beveled_box(f"{name}_HMul_{mz:.2f}", (width - ft, 0.055, 0.022), (0.0, 0.0, mz), mat=mats["white_paint"], bevel_w=0.003, coll=coll))
    # Burglar bars (exterior horizontal steel rods)
    for bi in range(4):
        bz = -height * 0.36 + bi * (height * 0.24)
        link(add_beveled_box(f"{name}_Burg_{bi}", (width - 0.02, 0.016, 0.016), (0.0, -0.045, bz), mat=mats["white_paint"], bevel_w=0.002, coll=coll))
    # Reflective glass pane + warm curtain backing
    link(add_beveled_box(f"{name}_Glass", (width - ft, 0.014, height - ft), (0.0, 0.015, 0.0), mat=mats["glass"], bevel_w=0.0, coll=coll))
    link(add_beveled_box(f"{name}_Curtain", (width - ft - 0.02, 0.02, height - ft - 0.02), (0.0, 0.08, 0.0), mat=mats["curtain"], bevel_w=0.0, coll=coll))
    return root


def build_durawall_segment(name, p0, p1, height, mats, coll):
    """Authentic Harare precast concrete durawall (slotted H-posts + stacked horizontal panels)."""
    v = Vector(p1) - Vector(p0)
    length = v.length
    ang = math.atan2(v.y, v.x)
    n_bays = max(1, int(round(length / 1.85)))
    bay_w = length / n_bays

    root = bpy.data.objects.new(name, None)
    root.location = p0
    root.rotation_euler = (0.0, 0.0, ang)
    coll.objects.link(root)

    for i in range(n_bays + 1):
        px = i * bay_w
        post = add_beveled_box(f"{name}_Post_{i}", (0.14, 0.14, height + 0.10), (px, 0.0, (height + 0.10) / 2.0), mat=mats["concrete"], bevel_w=0.012, uv_scale=0.5, coll=coll)
        post.parent = root
    n_slabs = 5
    slab_h = height / n_slabs
    for i in range(n_bays):
        cx = (i + 0.5) * bay_w
        for s in range(n_slabs):
            sz = (s + 0.5) * slab_h
            slab = add_beveled_box(f"{name}_Slab_{i}_{s}", (bay_w - 0.10, 0.065, slab_h - 0.012), (cx, 0.0, sz), mat=mats["concrete"], bevel_w=0.008, uv_scale=0.45, coll=coll)
            slab.parent = root
    return root


def build_chainlink_fence(name, p0, p1, height, mats, coll):
    """Galvanized steel posts + diagonal diamond-mesh chainlink wire lattice."""
    v = Vector(p1) - Vector(p0)
    length = v.length
    ang = math.atan2(v.y, v.x)
    n_bays = max(1, int(round(length / 2.2)))
    bay_w = length / n_bays

    root = bpy.data.objects.new(name, None)
    root.location = p0
    root.rotation_euler = (0.0, 0.0, ang)
    coll.objects.link(root)

    # Posts & top/bottom tension rails
    for i in range(n_bays + 1):
        px = i * bay_w
        post = add_cylinder(f"{name}_Post_{i}", 0.028, height + 0.06, (px, 0.0, (height + 0.06) / 2.0), segs=12, mat=mats["galv_steel"], coll=coll)
        post.parent = root
    for rz in (0.08, height - 0.04):
        rail = add_cylinder(f"{name}_Rail_{rz:.2f}", 0.016, length, (length / 2.0, 0.0, rz), rot=(0.0, math.pi / 2.0, 0.0), segs=10, mat=mats["galv_steel"], coll=coll)
        rail.parent = root

    # Single merged bmesh for diagonal diamond-mesh wire strands
    bm = bmesh.new()
    step = 0.14
    w_rad = 0.0038
    # Two families of 45-deg diagonals
    for direction in (1.0, -1.0):
        x_start = -height if direction > 0 else 0.0
        x_end = length if direction > 0 else length + height
        x = x_start
        while x <= x_end:
            # Segment from (x, 0, 0.08) to (x + dir*(height-0.12), 0, height-0.04) clipped to [0, length]
            z0, z1 = 0.08, height - 0.04
            x0, x1 = x, x + direction * (z1 - z0)
            # Clip x0, x1 to [0, length]
            if max(x0, x1) >= 0.0 and min(x0, x1) <= length:
                t_min, t_max = 0.0, 1.0
                dx = x1 - x0
                if abs(dx) > 1e-5:
                    t0 = (0.0 - x0) / dx
                    t1 = (length - x0) / dx
                    t_min = max(0.0, min(t0, t1))
                    t_max = min(1.0, max(t0, t1))
                if t_max > t_min + 0.02:
                    pa = Vector((x0 + dx * t_min, 0.0, z0 + (z1 - z0) * t_min))
                    pb = Vector((x0 + dx * t_max, 0.0, z0 + (z1 - z0) * t_max))
                    seg_v = pb - pa
                    seg_l = seg_v.length
                    mid = (pa + pb) * 0.5
                    # Thin wire quad strip (4-sided prism)
                    perp_y = Vector((0.0, w_rad, 0.0))
                    perp_n = Vector((-seg_v.z, 0.0, seg_v.x)).normalized() * w_rad
                    va = [bm.verts.new(pa + perp_y), bm.verts.new(pa + perp_n), bm.verts.new(pa - perp_y), bm.verts.new(pa - perp_n)]
                    vb = [bm.verts.new(pb + perp_y), bm.verts.new(pb + perp_n), bm.verts.new(pb - perp_y), bm.verts.new(pb - perp_n)]
                    for k in range(4):
                        kn = (k + 1) % 4
                        bm.faces.new((va[k], va[kn], vb[kn], vb[k]))
            x += step
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(f"{name}_Mesh")
    bm.to_mesh(me)
    bm.free()
    mobj = bpy.data.objects.new(f"{name}_Mesh", me)
    coll.objects.link(mobj)
    mobj.data.materials.append(mats["galv_steel"])
    mobj.parent = root
    return root


# ---------------------------------------------------------------------------
# Main Scene Construction
# ---------------------------------------------------------------------------
def build_scene(args: argparse.Namespace):
    assets = ensure_polyhaven_assets(args.cache)
    signs = generate_sign_textures(args.cache)

    clear_scene()
    scene = bpy.context.scene
    coll = scene.collection
    lib = ModelLibrary(assets["models"])

    tex = assets["textures"]
    mats = {
        "red_earth": make_pbr_material("Harare_RedEarth", tex["red_dirt_mud_01"], scale=(6.0, 6.0, 1.0), tint=(0.86, 0.54, 0.38), rough_mult=1.08, bump_strength=0.65),
        "plaster": make_pbr_material("Highfield_CreamPlaster", tex["beige_wall_001"], scale=(2.4, 2.4, 1.0), tint=(1.0, 0.96, 0.88), rough_mult=1.0, bump_strength=0.45),
        "brick": make_pbr_material("Highfield_FaceBrick", tex["brick_wall_001"], scale=(2.3, 2.3, 1.0), tint=(0.76, 0.62, 0.56), rough_mult=1.0, bump_strength=0.6),
        "brick_pavers": make_pbr_material("Harare_BrickPavers", tex["red_brick_pavers"], scale=(3.6, 3.6, 1.0), rough_mult=0.95, bump_strength=0.55),
        "concrete": make_pbr_material("Durawall_Concrete", tex["chipped_concrete"], scale=(3.2, 3.2, 1.0), rough_mult=1.05, bump_strength=0.5),
        "corrugated": make_pbr_material("House_CorrugatedRoof", tex["corrugated_iron"], scale=(2.2, 2.2, 1.0), tint=(0.82, 0.80, 0.78), metal=0.58, rough_mult=0.88, bump_strength=0.5),
        "corrugated_rust": make_pbr_material("Carport_RustyRoof", tex["rusty_corrugated_iron"], scale=(2.0, 2.0, 1.0), metal=0.52, rough_mult=0.95, bump_strength=0.55),
        "steel_dark": make_pbr_material("DarkSteel", tex["metal_plate_02"], scale=(1.5, 1.5, 1.0), tint=(0.32, 0.35, 0.38), metal=0.78, rough_mult=0.62, bump_strength=0.35),
        "galv_steel": make_pbr_material("GalvanizedSteel", tex["metal_plate_02"], scale=(1.5, 1.5, 1.0), tint=(0.82, 0.84, 0.86), metal=0.82, rough_mult=0.45, bump_strength=0.25),
        "timber": make_pbr_material("WorkbenchTimber", tex["dark_wooden_planks"], scale=(1.5, 1.5, 1.0), rough_mult=0.9, bump_strength=0.5),
        "oil_soil": make_pbr_material("OilStainSoil", tex["burned_ground_01"], scale=(2.0, 2.0, 1.0), tint=(0.40, 0.35, 0.30), rough_mult=0.9, bump_strength=0.6),
        "white_paint": make_simple_pbr_material("WhiteEnamelPaint", (0.90, 0.90, 0.87), roughness=0.36, metallic=0.12),
        "dark_sill": make_simple_pbr_material("SlateWindowSill", (0.14, 0.15, 0.16), roughness=0.55, metallic=0.05),
        "glass": make_simple_pbr_material("WindowGlass", (0.55, 0.66, 0.72), roughness=0.06, metallic=0.15, ior=1.52, trans=0.35),
        "curtain": make_simple_pbr_material("InteriorCurtain", (0.72, 0.64, 0.50), roughness=0.85),
        "wood_door": make_simple_pbr_material("VarnishedDoor", (0.34, 0.17, 0.08), roughness=0.38),
        "house_plaque": make_image_sign_material("HousePlaqueSign", signs["house_plaque"], roughness=0.35, metallic=0.15),
        "workshop_sign": make_image_sign_material("ChibweWorkshopSign", signs["workshop_sign"], roughness=0.45, metallic=0.10),
    }

    # 1. Red-Earth Harare Yard (subtle organic terrain)
    bm_g = bmesh.new()
    bmesh.ops.create_grid(bm_g, x_segments=48, y_segments=44, size=1.0)
    rng = random.Random(206)
    for v in bm_g.verts:
        v.co.x *= 10.5
        v.co.y *= 9.0
        if v.co.y < -0.5:
            v.co.z = 0.028 * math.sin(v.co.x * 0.48) * math.cos(v.co.y * 0.52) + rng.uniform(-0.010, 0.010)
        else:
            v.co.z = 0.0
    me_g = bpy.data.meshes.new("Highfield_RedEarth_Yard")
    bm_g.to_mesh(me_g)
    bm_g.free()
    for p in me_g.polygons:
        p.use_smooth = True
    g_obj = bpy.data.objects.new("Highfield_RedEarth_Yard", me_g)
    g_obj.location = (0.0, 0.0, 0.0)
    coll.objects.link(g_obj)
    g_obj.data.materials.append(mats["red_earth"])
    box_uv_project(g_obj, scale=0.22)

    # Brick-paved front walkway & driveway apron (matching Highfield reference photo!)
    add_beveled_box("BrickWalkway_Main", (2.55, 6.2, 0.065), (0.35, -3.55, 0.03), mat=mats["brick_pavers"], bevel_w=0.015, uv_scale=0.55, coll=coll)
    add_beveled_box("BrickWalkway_Branch", (3.65, 1.65, 0.065), (3.48, -1.65, 0.028), mat=mats["brick_pavers"], bevel_w=0.015, uv_scale=0.55, coll=coll)
    # Concrete curb edging along main walkway (right curb stops cleanly at carport branch)
    add_beveled_box("Walkway_Curb_L", (0.12, 6.25, 0.09), (-0.96, -3.55, 0.042), mat=mats["concrete"], bevel_w=0.012, uv_scale=0.5, coll=coll)
    add_beveled_box("Walkway_Curb_R_Front", (0.12, 4.15, 0.09), (1.66, -4.60, 0.042), mat=mats["concrete"], bevel_w=0.012, uv_scale=0.5, coll=coll)

    # 2. Classic Highfield Council House (X = -6.2 .. +2.6, Y = +0.4 .. +5.8)
    # Foundation concrete plinth
    add_beveled_box("House_Foundation", (9.1, 5.7, 0.16), (-1.8, 3.1, 0.08), mat=mats["concrete"], bevel_w=0.02, uv_scale=0.4, coll=coll)

    # Main house volume (left block X=-6.2..-0.3, Y=0.4..5.8; right rear block X=-0.3..+2.6, Y=2.0..5.8 -> recessed front veranda X=-0.3..+2.6, Y=0.4..2.0!)
    # Left living room block
    add_beveled_box("House_MainBody_L", (5.9, 5.4, 2.85), (-3.25, 3.1, 1.585), mat=mats["plaster"], bevel_w=0.015, uv_scale=0.35, coll=coll)
    # Face-brick lower dado plinth around left block (classic Old Highfield style!)
    add_beveled_box("House_BrickDado_L", (5.96, 5.46, 0.92), (-3.25, 3.1, 0.62), mat=mats["brick"], bevel_w=0.012, uv_scale=0.55, coll=coll)

    # Stepped brick corner quoins on front-left corner (exact detail from Highfield reference photo 1!)
    for qi in range(7):
        qz = 1.15 + qi * 0.25
        qw = 0.44 if qi % 2 == 0 else 0.28
        add_beveled_box(f"House_Quoin_FL_{qi}", (qw, 0.34, 0.21), (-6.22 + qw / 2.0, 0.40, qz), mat=mats["brick"], bevel_w=0.008, uv_scale=0.6, coll=coll)

    # Right rear block (behind recessed veranda)
    add_beveled_box("House_MainBody_R", (2.9, 3.8, 2.85), (1.15, 3.9, 1.585), mat=mats["plaster"], bevel_w=0.015, uv_scale=0.35, coll=coll)
    add_beveled_box("House_BrickDado_R", (2.96, 3.86, 0.92), (1.15, 3.9, 0.62), mat=mats["brick"], bevel_w=0.012, uv_scale=0.55, coll=coll)

    # Recessed Front Veranda (X = -0.3 .. +2.6, Y = 0.4 .. 2.0)
    add_beveled_box("Veranda_Floor", (2.95, 1.72, 0.18), (1.15, 1.18, 0.17), mat=mats["concrete"], bevel_w=0.015, uv_scale=0.45, coll=coll)
    add_beveled_box("Veranda_Step", (1.45, 0.38, 0.11), (0.85, 0.18, 0.055), mat=mats["concrete"], bevel_w=0.012, uv_scale=0.5, coll=coll)
    # Front-right veranda corner pier + overhead lintel beam
    add_beveled_box("Veranda_CornerPier", (0.28, 0.28, 2.85), (2.46, 0.54, 1.585), mat=mats["plaster"], bevel_w=0.012, uv_scale=0.4, coll=coll)
    add_beveled_box("Veranda_CornerPierBase", (0.32, 0.32, 0.92), (2.46, 0.54, 0.62), mat=mats["brick"], bevel_w=0.010, uv_scale=0.55, coll=coll)
    add_beveled_box("Veranda_HeaderBeam", (3.0, 0.28, 0.32), (1.15, 0.54, 2.85), mat=mats["plaster"], bevel_w=0.012, uv_scale=0.4, coll=coll)

    # Iconic White-Painted Steel Burglar-Bar Veranda Enclosure (exact detail from BOTH Highfield photos!)
    # Front grille (X = -0.30 .. +0.42 fixed panel; X = +0.42 .. +1.42 lockable security gate; X = +1.42 .. +2.32 fixed panel)
    for x0, x1, panel_name in ((-0.26, 0.42, "FrontL"), (1.44, 2.32, "FrontR")):
        n_b = max(4, int((x1 - x0) / 0.15))
        for i in range(n_b):
            bx = x0 + i * ((x1 - x0) / max(1, n_b - 1))
            add_beveled_box(f"VerandaGrille_{panel_name}_V{i}", (0.018, 0.018, 2.42), (bx, 0.54, 1.48), mat=mats["white_paint"], bevel_w=0.002, coll=coll)
        for hz in (0.32, 0.98, 1.65, 2.32, 2.66):
            add_beveled_box(f"VerandaGrille_{panel_name}_H{hz:.2f}", (x1 - x0 + 0.04, 0.022, 0.022), (0.5 * (x0 + x1), 0.54, hz), mat=mats["white_paint"], bevel_w=0.002, coll=coll)
    # Slightly ajar security gate in center of veranda
    gate_root = bpy.data.objects.new("Veranda_SecurityGate", None)
    gate_root.location = (0.44, 0.54, 0.27)
    gate_root.rotation_euler = (0.0, 0.0, math.radians(-22))
    coll.objects.link(gate_root)
    for gx in (0.0, 0.96):
        o = add_beveled_box(f"VerandaGate_Stile_{gx:.2f}", (0.032, 0.032, 2.36), (gx, 0.0, 1.18), mat=mats["white_paint"], bevel_w=0.003, coll=coll)
        o.parent = gate_root
    for i in range(1, 6):
        o = add_beveled_box(f"VerandaGate_Bar_{i}", (0.016, 0.016, 2.34), (i * 0.16, 0.0, 1.18), mat=mats["white_paint"], bevel_w=0.002, coll=coll)
        o.parent = gate_root
    for hz in (0.04, 0.78, 1.54, 2.32):
        o = add_beveled_box(f"VerandaGate_Rail_{hz:.2f}", (0.98, 0.026, 0.026), (0.48, 0.0, hz), mat=mats["white_paint"], bevel_w=0.002, coll=coll)
        o.parent = gate_root
    # Right side veranda grille (between corner pier and house wall)
    for i in range(9):
        gy = 0.68 + i * 0.155
        add_beveled_box(f"VerandaGrille_SideV_{i}", (0.018, 0.018, 2.42), (2.46, gy, 1.48), mat=mats["white_paint"], bevel_w=0.002, coll=coll)
    for hz in (0.32, 0.98, 1.65, 2.32, 2.66):
        add_beveled_box(f"VerandaGrille_SideH_{hz:.2f}", (0.022, 1.42, 0.022), (2.46, 1.32, hz), mat=mats["white_paint"], bevel_w=0.002, coll=coll)

    # Wooden front door inside veranda + interior veranda light
    add_beveled_box("House_FrontDoor", (0.94, 0.08, 2.08), (1.05, 1.98, 1.30), mat=mats["wood_door"], bevel_w=0.01, coll=coll)
    add_beveled_box("House_FrontDoorFrame", (1.06, 0.12, 2.15), (1.05, 2.00, 1.33), mat=mats["white_paint"], bevel_w=0.008, coll=coll)

    # Multi-pane steel casement windows (Front lounge window, Front-left bedroom window, Veranda window)
    add_steel_casement_window("Window_FrontLounge", (-2.15, 0.36, 1.82), 1.72, 1.24, mats, coll)
    add_steel_casement_window("Window_FrontBed", (-4.85, 0.36, 1.82), 1.32, 1.24, mats, coll)
    add_steel_casement_window("Window_LeftSide", (-6.24, 3.10, 1.82), 1.35, 1.22, mats, coll, rot_z=math.pi / 2.0)

    # Small slatted concrete wall air-vents near eaves (visible in both Highfield reference photos!)
    for vx in (-5.55, -3.50, -0.85):
        add_beveled_box(f"WallVent_{vx:.2f}", (0.24, 0.06, 0.16), (vx, 0.37, 2.72), mat=mats["dark_sill"], bevel_w=0.006, coll=coll)

    # Raised Face-Brick Flowerbed Planter along the front wall beneath the windows
    add_beveled_box("Front_Flowerbed_Wall", (5.45, 0.72, 0.44), (-3.35, 0.02, 0.22), mat=mats["brick"], bevel_w=0.012, uv_scale=0.6, coll=coll)
    add_beveled_box("Front_Flowerbed_Soil", (5.25, 0.54, 0.38), (-3.35, 0.02, 0.24), mat=mats["oil_soil"], bevel_w=0.005, uv_scale=0.8, coll=coll)

    # Enamel house address plaque
    add_sign_panel("Highfield_HousePlaque", 0.44, 0.20, 0.025, (-0.52, 0.35, 1.92), (0.0, 0.0, 0.0), mats["house_plaque"], mats["white_paint"], coll=coll)

    # 3. Classic Highfield Pitched Corrugated Iron Roof (Gable + Eaves + Fascia + Gutter + Downpipe)
    roof_pitch = math.radians(17.5)
    # Gable triangle end walls
    for gx in (-6.06, 2.46):
        bm_t = bmesh.new()
        v0 = bm_t.verts.new((0.0, -2.70, 0.0))
        v1 = bm_t.verts.new((0.0, 2.70, 0.0))
        v2 = bm_t.verts.new((0.0, 0.0, 2.70 * math.tan(roof_pitch)))
        bm_t.faces.new((v0, v1, v2))
        bmesh.ops.solidify(bm_t, geom=list(bm_t.faces), thickness=0.28)
        bmesh.ops.recalc_face_normals(bm_t, faces=bm_t.faces)
        mt = bpy.data.meshes.new(f"House_Gable_{gx:.1f}")
        bm_t.to_mesh(mt)
        bm_t.free()
        go = bpy.data.objects.new(f"House_Gable_{gx:.1f}", mt)
        go.location = (gx, 3.10, 3.01)
        coll.objects.link(go)
        go.data.materials.append(mats["plaster"])
        box_uv_project(go, scale=0.35)

    # Front & Back Corrugated Iron Roof Slopes
    slope_d = 3.28
    add_corrugated_roof_sheet("House_Roof_Front", 9.65, slope_d, (-1.80, 1.56, 3.42), tilt_x=roof_pitch, amp=0.022, pitch=0.115, mat=mats["corrugated"], coll=coll)
    add_corrugated_roof_sheet("House_Roof_Back", 9.65, slope_d, (-1.80, 4.64, 3.42), tilt_x=-roof_pitch, amp=0.022, pitch=0.115, mat=mats["corrugated"], coll=coll)
    # Ridge cap, white timber fascia boards, gutter & downpipe
    add_beveled_box("House_Roof_RidgeCap", (9.70, 0.24, 0.09), (-1.80, 3.10, 3.92), mat=mats["corrugated"], bevel_w=0.015, coll=coll)
    add_beveled_box("House_Front_Fascia", (9.68, 0.045, 0.22), (-1.80, 0.02, 2.94), mat=mats["white_paint"], bevel_w=0.006, coll=coll)
    add_beveled_box("House_Front_Gutter", (9.72, 0.11, 0.09), (-1.80, -0.05, 2.88), mat=mats["white_paint"], bevel_w=0.008, coll=coll)
    add_cylinder("House_Downpipe", 0.038, 2.82, (2.56, 0.10, 1.48), segs=12, mat=mats["white_paint"], coll=coll)

    # 4. Workshop Carport Bay (Chibwe's Yard, X = +2.7 .. +7.4, Y = -0.1 .. +5.5)
    add_beveled_box("Carport_ConcretePad", (4.85, 5.75, 0.12), (5.05, 2.75, 0.06), mat=mats["concrete"], bevel_w=0.018, uv_scale=0.38, coll=coll)
    # Subtle workshop grease/oil patch in center of bay
    oil_p = add_cylinder("Carport_OilPatch", 0.85, 0.008, (5.1, 2.2, 0.122), segs=24, mat=mats["oil_soil"], uv_scale=0.9, coll=coll)
    oil_p.scale = (1.3, 0.9, 1.0)

    # 4 heavy tubular steel carport posts + trusses + corrugated lean-to roof
    for px in (2.82, 7.25):
        for py in (0.12, 5.38):
            add_beveled_box(f"Carport_Base_{px:.1f}_{py:.1f}", (0.24, 0.24, 0.04), (px, py, 0.14), mat=mats["steel_dark"], bevel_w=0.005, coll=coll)
            h_p = 2.86 if px < 4.0 else 2.48
            add_cylinder(f"Carport_Post_{px:.1f}_{py:.1f}", 0.055, h_p, (px, py, 0.12 + h_p / 2.0), segs=16, mat=mats["steel_dark"], coll=coll)
    cp_tilt_y = math.atan2(2.86 - 2.48, 7.25 - 2.82)  # slopes gently down to right
    for py in (0.12, 2.75, 5.38):
        add_beveled_box(f"Carport_Rafter_{py:.1f}", (4.95, 0.09, 0.12), (5.04, py, 2.80), rot=(0.0, cp_tilt_y, 0.0), mat=mats["steel_dark"], bevel_w=0.006, coll=coll)
    for px in (3.1, 4.5, 5.9, 7.1):
        pz = 2.98 - (px - 2.82) * math.tan(cp_tilt_y)
        add_beveled_box(f"Carport_Purlin_{px:.1f}", (0.07, 5.85, 0.07), (px, 2.75, pz), rot=(0.0, cp_tilt_y, 0.0), mat=mats["timber"], bevel_w=0.005, coll=coll)

    # Corrugated lean-to roof on workshop carport
    add_corrugated_roof_sheet("Carport_Roof", 5.25, 6.05, (5.06, 2.75, 2.90), tilt_x=0.0, tilt_y=cp_tilt_y, amp=0.022, pitch=0.115, mat=mats["corrugated_rust"], coll=coll)

    # Chibwe Auto & Welding signboard on carport front eave
    add_sign_panel("Chibwe_WorkshopSign", 3.65, 0.72, 0.05, (5.04, -0.34, 2.68), (0.0, cp_tilt_y, 0.0), mats["workshop_sign"], mats["steel_dark"], coll=coll)

    # Heavy Mechanic's Workbench at rear of carport bay
    add_beveled_box("Workshop_BenchTop", (2.35, 0.78, 0.065), (5.05, 4.92, 0.96), mat=mats["timber"], bevel_w=0.01, uv_scale=0.7, coll=coll)
    add_beveled_box("Workshop_BenchShelf", (2.25, 0.68, 0.045), (5.05, 4.92, 0.34), mat=mats["timber"], bevel_w=0.008, uv_scale=0.7, coll=coll)
    for lx in (3.95, 6.15):
        for ly in (4.58, 5.26):
            add_beveled_box(f"BenchLeg_{lx:.1f}_{ly:.1f}", (0.06, 0.06, 0.84), (lx, ly, 0.54), mat=mats["steel_dark"], bevel_w=0.005, coll=coll)

    # 5. Durawall (Rear & Left) + Chainlink Perimeter & Welded Steel Gate (Right & Front)
    build_durawall_segment("Durawall_Rear", (-8.5, 6.8, 0.0), (8.5, 6.8, 0.0), 2.15, mats, coll)
    build_durawall_segment("Durawall_Left", (-8.5, -6.4, 0.0), (-8.5, 6.8, 0.0), 2.15, mats, coll)
    build_chainlink_fence("Chainlink_Right", (8.5, -6.4, 0.0), (8.5, 6.8, 0.0), 1.68, mats, coll)
    build_chainlink_fence("Chainlink_FrontLeft", (-8.5, -6.4, 0.0), (-1.1, -6.4, 0.0), 1.55, mats, coll)
    build_chainlink_fence("Chainlink_FrontRight", (2.0, -6.4, 0.0), (8.5, -6.4, 0.0), 1.55, mats, coll)

    # Concrete gate piers & half-open welded steel gate at the front entrance
    for gx in (-1.15, 2.05):
        add_beveled_box(f"GatePier_{gx:.1f}", (0.34, 0.34, 1.78), (gx, -6.4, 0.89), mat=mats["brick"], bevel_w=0.015, uv_scale=0.6, coll=coll)
        add_beveled_box(f"GatePierCap_{gx:.1f}", (0.42, 0.42, 0.08), (gx, -6.4, 1.82), mat=mats["concrete"], bevel_w=0.012, coll=coll)
    # Left gate leaf swung inward
    g_leaf = bpy.data.objects.new("FrontGate_LeafLeft", None)
    g_leaf.location = (-0.98, -6.4, 0.08)
    g_leaf.rotation_euler = (0.0, 0.0, math.radians(62))
    coll.objects.link(g_leaf)
    for z in (0.04, 0.72, 1.44):
        o = add_beveled_box(f"GateLeaf_Rail_{z:.2f}", (1.45, 0.035, 0.035), (0.725, 0.0, z), mat=mats["steel_dark"], bevel_w=0.004, coll=coll)
        o.parent = g_leaf
    for i in range(10):
        o = add_beveled_box(f"GateLeaf_Bar_{i}", (0.018, 0.018, 1.42), (0.04 + i * 0.152, 0.0, 0.74), mat=mats["steel_dark"], bevel_w=0.002, coll=coll)
        o.parent = g_leaf

    # 6. Real Poly Haven CC0 Photogrammetry 3D Models
    # Potted plants on veranda, walkway, and yard
    lib.place("potted_plant_01", "PottedPlant_VerandaL", (-0.52, -0.35, 0.0), rot_z=0.3, target_height=0.92, coll=coll)
    lib.place("potted_plant_02", "PottedPlant_VerandaR", (2.15, -0.35, 0.0), rot_z=1.1, target_height=0.84, coll=coll)
    lib.place("potted_plant_04", "PottedPlant_Stoop", (1.88, 1.45, 0.26), rot_z=-0.5, target_height=0.72, coll=coll)
    lib.place("anthurium_botany_01", "PottedAnthurium_Step", (-0.25, 0.12, 0.0), rot_z=0.7, target_height=0.62, coll=coll)

    # Lush front flowerbed & yard shrubs
    lib.place("fern_02", "BedFern_01", (-5.2, 0.02, 0.42), rot_z=0.2, target_height=0.58, coll=coll)
    lib.place("shrub_02", "BedShrub_01", (-3.9, 0.02, 0.42), rot_z=1.0, target_height=0.78, coll=coll)
    lib.place("fern_02", "BedFern_02", (-2.6, 0.02, 0.42), rot_z=2.1, target_height=0.56, coll=coll)
    lib.place("shrub_02", "BedShrub_02", (-1.5, 0.02, 0.42), rot_z=-0.4, target_height=0.72, coll=coll)
    lib.place("shrub_01", "YardShrub_CornerL", (-7.4, -4.6, 0.0), rot_z=0.5, target_height=1.55, coll=coll)
    lib.place("shrub_02", "YardShrub_LeftMid", (-7.3, -0.8, 0.0), rot_z=1.8, target_height=1.25, coll=coll)
    lib.place("shrub_01", "YardShrub_RightGate", (6.8, -4.8, 0.0), rot_z=-0.9, target_height=1.42, coll=coll)

    # Yard & veranda domestic details
    lib.place("watering_can_metal_01", "WateringCan", (-1.35, -0.78, 0.0), rot_z=0.6, target_height=0.38, coll=coll)
    lib.place("garden_hose_wall_mounted_01", "GardenHose_Wall", (-6.28, 1.35, 1.05), rot_z=-math.pi / 2.0, target_height=0.55, coll=coll)
    lib.place("painted_wooden_bench", "Yard_Bench", (-4.55, -3.75, 0.0), rot_z=0.22, target_height=0.82, coll=coll)
    lib.place("plastic_monobloc_chair_01", "Yard_Chair_01", (-2.65, -3.15, 0.0), rot_z=-0.55, target_height=0.83, coll=coll)
    lib.place("plastic_monobloc_chair_01", "Veranda_Chair", (0.15, 1.25, 0.26), rot_z=0.35, target_height=0.83, coll=coll)

    # Workshop Carport Bay Props (Chibwe's mechanic & welding setup!)
    lib.place("metal_tool_chest", "Workshop_ToolChest", (3.35, 4.78, 0.12), rot_z=0.05, target_height=1.08, coll=coll)
    lib.place("metal_toolbox", "Workshop_Toolbox", (4.52, 4.92, 0.995), rot_z=-0.22, target_height=0.28, coll=coll)
    lib.place("bench_vice_01", "Workshop_BenchVice", (5.68, 4.62, 0.995), rot_z=math.pi, target_height=0.24, coll=coll)
    lib.place("steel_frame_shelves_01", "Workshop_Shelves", (6.85, 3.65, 0.12), rot_z=-math.pi / 2.0, target_height=1.82, coll=coll)
    lib.place("old_tyre", "Workshop_Tyre_1", (6.55, 1.15, 0.12), rot_z=0.3, target_height=0.26, coll=coll)
    lib.place("old_tyre", "Workshop_Tyre_2", (6.52, 1.18, 0.38), rot_z=1.1, target_height=0.26, coll=coll)
    lib.place("rusted_wheel_rim_01", "Workshop_WheelRim", (5.82, 0.85, 0.12), rot_z=0.6, target_height=0.24, coll=coll)
    lib.place("Barrel_02", "Workshop_OilDrum", (6.65, 5.05, 0.12), rot_z=0.4, target_height=0.90, coll=coll)
    lib.place("metal_jerrycan", "Workshop_MetalJerrycan", (3.55, 3.55, 0.12), rot_z=0.7, target_height=0.47, coll=coll)
    lib.place("plastic_jerrycan", "Workshop_PlasticJerrycan", (3.98, 3.65, 0.12), rot_z=-0.3, target_height=0.45, coll=coll)
    lib.place("wooden_ladder", "Workshop_Ladder", (7.45, 2.35, 0.0), rot_z=math.pi / 2.0 + 0.18, target_height=1.95, coll=coll)

    # Subtle warm veranda & workshop task lights
    for lname, lloc, lenergy in (
        ("Veranda_PorchLight", (1.15, 1.25, 2.68), 85.0),
        ("Carport_WorkLight", (5.05, 2.85, 2.55), 140.0),
    ):
        ld = bpy.data.lights.new(name=lname, type="POINT")
        ld.energy = lenergy
        ld.color = (1.0, 0.86, 0.64)
        ld.shadow_soft_size = 0.25
        lo = bpy.data.objects.new(name=lname, object_data=ld)
        lo.location = lloc
        coll.objects.link(lo)

    # 7. World HDRI + Harare Afternoon Sun
    world = bpy.data.worlds.new("Highfield_Harare_World")
    scene.world = world
    world.use_nodes = True
    world.cycles.sampling_method = 'MANUAL'
    world.cycles.sample_map_resolution = 256
    wnt = world.node_tree
    wnt.nodes.clear()
    wout = wnt.nodes.new("ShaderNodeOutputWorld")
    wbg = wnt.nodes.new("ShaderNodeBackground")
    wbg.inputs["Strength"].default_value = 0.85
    wenv = wnt.nodes.new("ShaderNodeTexEnvironment")
    wenv.image = bpy.data.images.load(assets["hdri"], check_existing=True)
    wmp = wnt.nodes.new("ShaderNodeMapping")
    wmp.inputs["Rotation"].default_value = (0.0, 0.0, math.radians(140))
    wtc = wnt.nodes.new("ShaderNodeTexCoord")
    wnt.links.new(wtc.outputs["Generated"], wmp.inputs["Vector"])
    wnt.links.new(wmp.outputs["Vector"], wenv.inputs["Vector"])
    wnt.links.new(wenv.outputs["Color"], wbg.inputs["Color"])
    wnt.links.new(wbg.outputs["Background"], wout.inputs["Surface"])

    sun_data = bpy.data.lights.new(name="Harare_Sun", type="SUN")
    sun_data.energy = 3.8
    sun_data.color = (1.0, 0.91, 0.78)
    sun_data.angle = math.radians(1.0)
    sun_obj = bpy.data.objects.new(name="Harare_Sun", object_data=sun_data)
    sun_obj.rotation_euler = (math.radians(52), math.radians(14), math.radians(-32))
    coll.objects.link(sun_obj)

    # 8. Hero Camera (3/4 view showing red-earth yard, brick walkway, council house veranda & workshop carport bay)
    cam_data = bpy.data.cameras.new(name="HeroCamera")
    cam_data.lens = 32.0
    cam_data.clip_end = 250.0
    cam_obj = bpy.data.objects.new(name="HeroCamera", object_data=cam_data)
    cam_obj.location = (-6.4, -10.4, 3.15)
    direction = Vector((0.85, 1.85, 1.55)) - cam_obj.location
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    coll.objects.link(cam_obj)
    scene.camera = cam_obj

    # 9. Cycles CPU Render Config (NO OIDN denoiser, 1280x720, 32-48 samples)
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = args.samples
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.use_denoising = False
    scene.cycles.adaptive_threshold = 0.03
    scene.cycles.max_bounces = 4
    scene.cycles.diffuse_bounces = 2
    scene.cycles.glossy_bounces = 2
    scene.cycles.transmission_bounces = 2
    scene.cycles.transparent_max_bounces = 4
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 720
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "Filmic"
    scene.view_settings.look = "Medium High Contrast"
    scene.view_settings.exposure = 0.05

    # Clean up hidden templates before stats & export
    tpl_coll = bpy.data.collections.get("_Templates")
    if tpl_coll is not None:
        for o in list(tpl_coll.objects):
            bpy.data.objects.remove(o, do_unlink=True)
        bpy.data.collections.remove(tpl_coll)
        bpy.ops.outliner.orphans_purge(do_local_ids=True, do_linked_ids=True, do_recursive=True)

    # GLB export embeds textures directly from disk (avoids RAM duplication)

    deps = bpy.context.evaluated_depsgraph_get()
    total_verts, total_faces = 0, 0
    for o in scene.objects:
        if o.type == "MESH":
            me_eval = o.evaluated_get(deps).to_mesh()
            total_verts += len(me_eval.vertices)
            total_faces += len(me_eval.polygons)
            o.evaluated_get(deps).to_mesh_clear()

    # Render Cycles Preview FIRST (before glTF export allocates encoder buffers)
    if not args.skip_render:
        scene.render.use_simplify = True
        scene.cycles.texture_limit_render = '128'
        scene.cycles.use_auto_tile = True
        scene.cycles.tile_size = 256
        scene.cycles.use_adaptive_sampling = True
        scene.cycles.adaptive_threshold = 0.08
        scene.cycles.max_bounces = 2
        scene.cycles.diffuse_bounces = 1
        scene.cycles.glossy_bounces = 1
        scene.cycles.transmission_bounces = 1
        scene.cycles.transparent_max_bounces = 2
        scene.cycles.volume_bounces = 0
        scene.cycles.caustics_reflective = False
        scene.cycles.caustics_refractive = False
        scene.cycles.sample_clamp_indirect = 3.0
        os.makedirs(os.path.dirname(args.preview), exist_ok=True)
        scene.render.filepath = args.preview
        bpy.ops.render.render(write_still=True)

    # Export full-resolution GLB
    if not args.skip_export:
        os.makedirs(os.path.dirname(args.out), exist_ok=True)
        bpy.ops.export_scene.gltf(
            filepath=args.out,
            export_format="GLB",
            export_image_format="AUTO",
            export_texcoords=True,
            export_normals=True,
            export_materials="EXPORT",
            export_lights=True,
            export_apply=True,
        )

    print(json.dumps({
        "scene": "highfield_chibwe_yard",
        "glb_path": args.out,
        "glb_bytes": os.path.getsize(args.out) if os.path.exists(args.out) else 0,
        "preview_path": args.preview,
        "preview_bytes": os.path.getsize(args.preview) if os.path.exists(args.preview) else 0,
        "vertices": total_verts,
        "faces": total_faces,
        "polyhaven_hdri": POLYHAVEN_HDRI,
        "polyhaven_textures": POLYHAVEN_TEXTURES,
        "polyhaven_models": POLYHAVEN_MODELS,
    }, indent=2))


if __name__ == "__main__":
    build_scene(parse_args())
