#!/usr/bin/env python3
"""
LOC-06: KwaMereki (Warren Park, Harare) Gochi-Gochi Braai Yard — Photorealistic PBR Blender 3.4.1 Builder
Exports:  kwamereki_braai_yard.glb
Preview:  preview_loc06_kwamereki_braai.png (1280x720 Cycles CPU, no OIDN)

Uses NO-SIGN-IN Poly Haven CC0 PBR texture maps, HDRI, and CC0 photogrammetry 3D models
from https://api.polyhaven.com, combined with high-detail corrugated/beveled architectural
geometry grounded in real KwaMereki Warren Park Harare reference photos.
"""

import argparse
import glob
import json
import math
import os
import random
import subprocess
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector
from PIL import Image, ImageDraw, ImageFilter, ImageFont

UA = "Mozilla/5.0 (compatible; Google-Agent; +https://developers.google.com/crawling/docs/crawlers-fetchers/google-agent)"
DEFAULT_CACHE = "/working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d/intermediate/pbr_cache_loc06"
DEFAULT_OUT = "/working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d/output/loc06/kwamereki_braai_yard.glb"
DEFAULT_PREVIEW = "/working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d/output/loc06/preview_loc06_kwamereki_braai.png"

POLYHAVEN_HDRI = "kloofendal_48d_partly_cloudy"

POLYHAVEN_TEXTURES = [
    "red_dirt_mud_01",
    "chipped_concrete",
    "beige_wall_001",
    "brick_wall_001",
    "corrugated_iron",
    "rusty_corrugated_iron",
    "metal_plate_02",
    "rust_coarse_01",
    "burned_ground_01",
    "dark_wooden_planks",
    "checkered_pavement_tiles",
]

POLYHAVEN_MODELS = [
    "wooden_picnic_table",
    "painted_wooden_bench",
    "plastic_monobloc_chair_01",
    "outdoor_table_chair_set_01",
    "plastic_crate_01",
    "plastic_crate_02",
    "plastic_crate_03",
    "wine_bottles_01",
    "Barrel_01",
    "metal_trash_can",
    "hanging_industrial_lamp",
    "wooden_cutting_board",
    "brass_pan_01",
    "pot_enamel_01",
    "trashbag",
    "plastic_jerrycan",
    "shrub_02",
]


def parse_args() -> argparse.Namespace:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    parser = argparse.ArgumentParser(description="Build photorealistic KwaMereki Braai Yard GLB + Cycles Preview")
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

    # 1. HDRI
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

    # 2. PBR Textures (1k jpg/png)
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

    # 3. 3D Models (1k glTF)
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
# Procedural Weathered Signage Textures (PIL)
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
    sdir = os.path.join(cache_dir, "signs_kwamereki")
    os.makedirs(sdir, exist_ok=True)
    paths = {}

    # 1. Main KwaMereki Fascia Banner (Terracotta-Orange/Red with white lettering & Harare weathering)
    fascia_path = os.path.join(sdir, "kwamereki_fascia.png")
    W, H = 2048, 256
    img = Image.new("RGB", (W, H), (188, 62, 34))
    draw = ImageDraw.Draw(img)
    # Subtle horizontal color bands & top/bottom weathered trim
    draw.rectangle([0, 0, W, 18], fill=(238, 178, 42))
    draw.rectangle([0, H - 18, W, H], fill=(238, 178, 42))
    draw.rectangle([0, 18, W, 28], fill=(132, 38, 22))
    draw.rectangle([0, H - 28, W, H - 18], fill=(132, 38, 22))

    # Add authentic rain streaks & dust speckles
    rng = random.Random(42)
    for _ in range(280):
        x = rng.randint(0, W - 1)
        h_s = rng.randint(25, 160)
        c = rng.randint(120, 160)
        draw.line([(x, 0), (x, h_s)], fill=(c, int(c * 0.42), int(c * 0.28)), width=rng.randint(1, 3))
    for _ in range(1800):
        x, y = rng.randint(0, W - 1), rng.randint(0, H - 1)
        d = rng.randint(-20, 20)
        px = img.getpixel((x, y))
        img.putpixel((x, y), tuple(max(0, min(255, v + d)) for v in px))

    font_big = load_font(94, bold=True)
    font_sub = load_font(44, bold=True)
    text_main = "GOCHI GOCHI PA MEREKI"
    text_sub = "WARREN PARK  •  FRESH BRAAI  •  BUTCHERY & GRILL"
    bb1 = draw.textbbox((0, 0), text_main, font=font_big)
    tw1 = bb1[2] - bb1[0]
    draw.text(((W - tw1) // 2 + 4, 40 + 4), text_main, font=font_big, fill=(65, 18, 12))
    draw.text(((W - tw1) // 2, 40), text_main, font=font_big, fill=(252, 246, 232))
    bb2 = draw.textbbox((0, 0), text_sub, font=font_sub)
    tw2 = bb2[2] - bb2[0]
    draw.text(((W - tw2) // 2, 162), text_sub, font=font_sub, fill=(255, 220, 110))
    img.save(fascia_path)
    paths["fascia"] = fascia_path

    # 2. Rooftop Elevated Sign ("KWA MEREKI BUTCHERY")
    roof_path = os.path.join(sdir, "kwamereki_roofsign.png")
    W2, H2 = 1024, 256
    img2 = Image.new("RGB", (W2, H2), (242, 236, 220))
    d2 = ImageDraw.Draw(img2)
    d2.rectangle([8, 8, W2 - 8, H2 - 8], outline=(175, 42, 26), width=14)
    for _ in range(120):
        x = rng.randint(10, W2 - 10)
        d2.line([(x, 12), (x, rng.randint(40, 140))], fill=(224, 214, 196), width=2)
    f_r1 = load_font(84, bold=True)
    f_r2 = load_font(42, bold=True)
    t1 = "KWA MEREKI"
    t2 = "OPEN-AIR BRAAI MARKET"
    b1 = d2.textbbox((0, 0), t1, font=f_r1)
    d2.text(((W2 - (b1[2] - b1[0])) // 2, 36), t1, font=f_r1, fill=(175, 38, 22))
    b2 = d2.textbbox((0, 0), t2, font=f_r2)
    d2.text(((W2 - (b2[2] - b2[0])) // 2, 152), t2, font=f_r2, fill=(38, 42, 46))
    img2.save(roof_path)
    paths["roofsign"] = roof_path

    # 3. Chalkboard Menu Board
    menu_path = os.path.join(sdir, "kwamereki_menu.png")
    Wm, Hm = 512, 640
    im = Image.new("RGB", (Wm, Hm), (28, 32, 30))
    dm = ImageDraw.Draw(im)
    dm.rectangle([10, 10, Wm - 10, Hm - 10], outline=(165, 112, 64), width=12)
    fm1 = load_font(44, bold=True)
    fm2 = load_font(32, bold=False)
    dm.text((48, 36), "GOCHI GOCHI", font=fm1, fill=(248, 204, 88))
    dm.line([(40, 96), (Wm - 40, 96)], fill=(210, 200, 180), width=3)
    items = [
        "T-BONE STEAK ........ $5",
        "BOEREWORS ........... $3",
        "PORK CHOPS .......... $4",
        "HALF CHICKEN ........ $5",
        "SADZA & MURIWO ...... $2",
        "CHAKALAKA ........... $1",
        "COLD DRINKS ......... $1",
    ]
    y = 128
    for line in items:
        dm.text((42, y), line, font=fm2, fill=(238, 236, 225))
        y += 64
    im.save(menu_path)
    paths["menu"] = menu_path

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

    # Diffuse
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

    # Roughness (prefer Rough map, fallback to ARM G channel)
    if "rough" in maps:
        img_r = bpy.data.images.load(maps["rough"], check_existing=True)
        img_r.colorspace_settings.name = "Non-Color"
        tex_r = nt.nodes.new("ShaderNodeTexImage")
        tex_r.image = img_r
        nt.links.new(mp.outputs["Vector"], tex_r.inputs["Vector"])
        if abs(rough_mult - 1.0) > 0.01:
            math_n = nt.nodes.new("ShaderNodeMath")
            math_n.operation = "MULTIPLY"
            math_n.use_clamp = True
            math_n.inputs[1].default_value = rough_mult
            nt.links.new(tex_r.outputs["Color"], math_n.inputs[0])
            nt.links.new(math_n.outputs["Value"], bsdf.inputs["Roughness"])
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

    # Normal map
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


def make_image_sign_material(name: str, image_path: str, roughness=0.42, metallic=0.08):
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


def make_simple_pbr_material(name: str, color, roughness=0.5, metallic=0.0, emission=None, emission_strength=0.0, alpha=1.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if emission is not None and emission_strength > 0:
        bsdf.inputs["Emission"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    if alpha < 1.0:
        bsdf.inputs["Alpha"].default_value = alpha
        mat.blend_method = "BLEND"
    return mat


def box_uv_project(obj, scale=1.0):
    """Apply clean world-scale cubic box UV mapping via bmesh (no flat stretched UVs)."""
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


def add_cylinder(name, radius, depth, loc, rot=(0, 0, 0), segs=24, mat=None, uv_scale=0.6, coll=None):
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


def add_corrugated_roof_sheet(name, width, depth, loc, tilt_rad, amp=0.022, pitch=0.11, thickness=0.008, mat=None, coll=None):
    """True sinusoidal corrugated iron sheet with thickness — never a flat plane."""
    bm = bmesh.new()
    nx = max(48, int(width / (pitch / 6.0)))
    ny = 12
    top_grid = []
    bot_grid = []
    for iy in range(ny + 1):
        y = -depth / 2.0 + (depth * iy / ny)
        row_t, row_b = [], []
        for ix in range(nx + 1):
            x = -width / 2.0 + (width * ix / nx)
            z = amp * math.sin(2.0 * math.pi * x / pitch)
            row_t.append(bm.verts.new((x, y, z + thickness / 2.0)))
            row_b.append(bm.verts.new((x, y, z - thickness / 2.0)))
        top_grid.append(row_t)
        bot_grid.append(row_b)

    for iy in range(ny):
        for ix in range(nx):
            bm.faces.new((top_grid[iy][ix], top_grid[iy][ix + 1], top_grid[iy + 1][ix + 1], top_grid[iy + 1][ix]))
            bm.faces.new((bot_grid[iy][ix], bot_grid[iy + 1][ix], bot_grid[iy + 1][ix + 1], bot_grid[iy][ix + 1]))

    # Edge caps along front & back eaves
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
    obj.rotation_euler = (tilt_rad, 0.0, 0.0)
    (coll or bpy.context.scene.collection).objects.link(obj)
    if mat:
        obj.data.materials.append(mat)
    box_uv_project(obj, scale=0.45)
    return obj


def add_sign_panel(name, width, height, depth, loc, rot, mat_front, mat_frame, coll=None):
    """Framed steel signboard with exact 0..1 planar UVs on the front face."""
    # Back/frame box
    add_beveled_box(f"{name}_Frame", (width + 0.06, depth, height + 0.06), loc, rot=rot, mat=mat_frame, bevel_w=0.01, coll=coll)
    # Front textured face
    bm = bmesh.new()
    hw, hh = width / 2.0, height / 2.0
    v0 = bm.verts.new((-hw, -depth / 2.0 - 0.004, -hh))
    v1 = bm.verts.new((hw, -depth / 2.0 - 0.004, -hh))
    v2 = bm.verts.new((hw, -depth / 2.0 - 0.004, hh))
    v3 = bm.verts.new((-hw, -depth / 2.0 - 0.004, hh))
    f = bm.faces.new((v0, v1, v2, v3))
    uv_layer = bm.loops.layers.uv.verify()
    uvs = [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]
    for loop, uv in zip(f.loops, uvs):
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
# Poly Haven glTF Model Importer & Grounding Helper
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
        # Compute world bounding box of all imported meshes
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
        # Bake transforms into a single root empty with normalized bottom-center origin
        root = bpy.data.objects.new(f"_tpl_{key}", None)
        bpy.context.scene.collection.objects.link(root)
        # Keep only mesh objects, bake their world matrix relative to center_xy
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
        # Hide template far out of view / unlink from main scene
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
# High-Detail Split-Drum Charcoal Braai Grill Builder
# ---------------------------------------------------------------------------
def build_split_drum_braai(name, loc, rot_z, mats, coll, seed=1):
    rng = random.Random(seed)
    root = bpy.data.objects.new(name, None)
    root.location = loc
    root.rotation_euler = (0.0, 0.0, rot_z)
    coll.objects.link(root)

    def link(obj):
        obj.parent = root
        return obj

    drum_len = 0.92
    drum_r = 0.29
    drum_z = 0.82

    # 1. Half-cylinder split oil drum shell (with thickness + rolled reinforcing ribs)
    bm = bmesh.new()
    segs_arc = 28
    segs_len = 16
    thick = 0.012
    outer_grid, inner_grid = [], []
    for ix in range(segs_len + 1):
        x = -drum_len / 2.0 + drum_len * ix / segs_len
        # Rolling ribs at x = -0.18, +0.18 and end rims
        rib = 0.0
        for rx in (-0.17, 0.17):
            d = abs(x - rx)
            if d < 0.03:
                rib = max(rib, 0.014 * math.cos(d / 0.03 * math.pi * 0.5))
        if abs(abs(x) - drum_len / 2.0) < 0.025:
            rib = max(rib, 0.012)
        ro, ri = [], []
        for ia in range(segs_arc + 1):
            ang = math.pi + math.pi * (ia / segs_arc)  # bottom half pi..2*pi
            r_out = drum_r + rib
            r_in = drum_r - thick + rib * 0.5
            ro.append(bm.verts.new((x, r_out * math.cos(ang), drum_z + r_out * math.sin(ang))))
            ri.append(bm.verts.new((x, r_in * math.cos(ang), drum_z + r_in * math.sin(ang))))
        outer_grid.append(ro)
        inner_grid.append(ri)

    for ix in range(segs_len):
        for ia in range(segs_arc):
            bm.faces.new((outer_grid[ix][ia], outer_grid[ix + 1][ia], outer_grid[ix + 1][ia + 1], outer_grid[ix][ia + 1]))
            bm.faces.new((inner_grid[ix][ia], inner_grid[ix][ia + 1], inner_grid[ix + 1][ia + 1], inner_grid[ix + 1][ia]))
    # Top cut lip rims
    for ix in range(segs_len):
        bm.faces.new((outer_grid[ix][0], inner_grid[ix][0], inner_grid[ix + 1][0], outer_grid[ix + 1][0]))
        bm.faces.new((outer_grid[ix][segs_arc], outer_grid[ix + 1][segs_arc], inner_grid[ix + 1][segs_arc], inner_grid[ix][segs_arc]))
    # End caps (semicircular plates)
    for end_idx, flip in ((0, True), (segs_len, False)):
        c_out = bm.verts.new(((-drum_len / 2.0 if end_idx == 0 else drum_len / 2.0), 0.0, drum_z))
        for ia in range(segs_arc):
            if flip:
                bm.faces.new((c_out, outer_grid[end_idx][ia + 1], outer_grid[end_idx][ia]))
            else:
                bm.faces.new((c_out, outer_grid[end_idx][ia], outer_grid[end_idx][ia + 1]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(f"{name}_Drum")
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    drum_obj = bpy.data.objects.new(f"{name}_Drum", me)
    coll.objects.link(drum_obj)
    drum_obj.data.materials.append(mats["drum_rust"])
    box_uv_project(drum_obj, scale=1.2)
    link(drum_obj)

    # 2. Welded angle-iron A-frame legs + cross braces + bottom charcoal tray
    for sx in (-0.38, 0.38):
        for sy in (-1, 1):
            leg = add_beveled_box(
                f"{name}_Leg_{sx}_{sy}",
                (0.036, 0.036, 0.84),
                (sx, sy * 0.24, 0.41),
                rot=(sy * -0.14, 0.0, 0.0),
                mat=mats["steel_dark"],
                bevel_w=0.004,
                coll=coll,
            )
            link(leg)
        brace = add_beveled_box(
            f"{name}_SideBrace_{sx}",
            (0.03, 0.56, 0.03),
            (sx, 0.0, 0.26),
            mat=mats["steel_dark"],
            bevel_w=0.004,
            coll=coll,
        )
        link(brace)
    link(add_beveled_box(f"{name}_LongBrace", (0.78, 0.03, 0.03), (0.0, 0.0, 0.26), mat=mats["steel_dark"], bevel_w=0.004, coll=coll))
    # Side steel prep shelf
    link(add_beveled_box(f"{name}_PrepShelf", (0.28, 0.54, 0.024), (drum_len / 2.0 + 0.16, 0.0, drum_z - 0.03), mat=mats["steel_dark"], bevel_w=0.005, coll=coll))

    # 3. Welded iron cooking grate (outer frame + 15 cross bars)
    grate_z = drum_z + 0.018
    for sy in (-drum_r + 0.02, drum_r - 0.02):
        link(add_beveled_box(f"{name}_GrateRail_{sy}", (drum_len + 0.04, 0.018, 0.016), (0.0, sy, grate_z), mat=mats["grate_iron"], bevel_w=0.003, coll=coll))
    for i in range(17):
        gx = -drum_len / 2.0 + 0.03 + i * ((drum_len - 0.06) / 16.0)
        link(add_cylinder(f"{name}_GrateBar_{i}", 0.0055, drum_r * 1.92, (gx, 0.0, grate_z), rot=(math.pi / 2.0, 0.0, 0.0), segs=10, mat=mats["grate_iron"], coll=coll))

    # 4. Heaped Charcoal Ash Bed + Faceted Glowing Embers
    bm_ash = bmesh.new()
    bmesh.ops.create_grid(bm_ash, x_segments=14, y_segments=8, size=1.0)
    for v in bm_ash.verts:
        v.co.x *= (drum_len * 0.46)
        v.co.y *= (drum_r * 0.85)
        bump = 0.035 * math.cos(v.co.y / drum_r * math.pi * 0.5) + rng.uniform(-0.018, 0.022)
        v.co.z = drum_z - 0.11 + bump
    me_ash = bpy.data.meshes.new(f"{name}_AshBed")
    bm_ash.to_mesh(me_ash)
    bm_ash.free()
    ash_obj = bpy.data.objects.new(f"{name}_AshBed", me_ash)
    coll.objects.link(ash_obj)
    ash_obj.data.materials.append(mats["charcoal_bed"])
    box_uv_project(ash_obj, scale=2.0)
    link(ash_obj)

    # Faceted glowing charcoal chunks (single merged mesh for embers + dark coals)
    bm_glow = bmesh.new()
    bm_coal = bmesh.new()
    for _ in range(38):
        cx = rng.uniform(-drum_len * 0.40, drum_len * 0.40)
        cy = rng.uniform(-drum_r * 0.65, drum_r * 0.65)
        cz = drum_z - 0.085 + rng.uniform(-0.01, 0.025)
        rad = rng.uniform(0.022, 0.044)
        target_bm = bm_glow if rng.random() < 0.58 else bm_coal
        res = bmesh.ops.create_icosphere(target_bm, subdivisions=1, radius=rad)
        rot_m = Euler((rng.uniform(0, 3), rng.uniform(0, 3), rng.uniform(0, 3))).to_matrix()
        for v in res["verts"]:
            v.co.x *= rng.uniform(0.75, 1.35)
            v.co.y *= rng.uniform(0.75, 1.25)
            v.co.z *= rng.uniform(0.55, 0.95)
            v.co = rot_m @ v.co + Vector((cx, cy, cz))

    for suffix, b_m, mat_k in (("Embers", bm_glow, "ember_glow"), ("Coals", bm_coal, "charcoal_bed")):
        m_c = bpy.data.meshes.new(f"{name}_{suffix}")
        b_m.to_mesh(m_c)
        b_m.free()
        o_c = bpy.data.objects.new(f"{name}_{suffix}", m_c)
        coll.objects.link(o_c)
        o_c.data.materials.append(mats[mat_k])
        link(o_c)

    # 5. Sizzling Braai Meat (T-bones + coiled boerewors on the grate)
    for mx, my, mw, md in ((-0.26, -0.04, 0.18, 0.12), (-0.02, 0.06, 0.16, 0.11), (0.24, -0.05, 0.17, 0.12)):
        steak = add_beveled_box(
            f"{name}_Steak_{mx:.2f}",
            (mw, md, 0.026),
            (mx, my, grate_z + 0.020),
            rot=(0.0, 0.0, rng.uniform(-0.4, 0.4)),
            mat=mats["braai_meat"],
            bevel_w=0.009,
            coll=coll,
        )
        link(steak)
    # Coiled boerewors ring
    bm_w = bmesh.new()
    turns = 2.3
    steps = 48
    r_tube = 0.015
    prev_ring = None
    for i in range(steps + 1):
        t = i / steps
        ang = t * turns * 2.0 * math.pi
        rad = 0.03 + t * 0.085
        center = Vector((0.06 + rad * math.cos(ang), -0.09 + rad * math.sin(ang), grate_z + 0.022))
        tangent = Vector((-math.sin(ang), math.cos(ang), 0.0)).normalized()
        normal = Vector((math.cos(ang), math.sin(ang), 0.0)).normalized()
        binorm = Vector((0.0, 0.0, 1.0))
        ring = []
        for j in range(8):
            a2 = j * 2.0 * math.pi / 8.0
            p = center + (normal * math.cos(a2) + binorm * math.sin(a2)) * r_tube
            ring.append(bm_w.verts.new(p))
        if prev_ring:
            for j in range(8):
                jn = (j + 1) % 8
                bm_w.faces.new((prev_ring[j], prev_ring[jn], ring[jn], ring[j]))
        prev_ring = ring
    bmesh.ops.recalc_face_normals(bm_w, faces=bm_w.faces)
    me_w = bpy.data.meshes.new(f"{name}_Boerewors")
    bm_w.to_mesh(me_w)
    bm_w.free()
    for p in me_w.polygons:
        p.use_smooth = True
    w_obj = bpy.data.objects.new(f"{name}_Boerewors", me_w)
    coll.objects.link(w_obj)
    w_obj.data.materials.append(mats["boerewors"])
    link(w_obj)

    # 6. Warm Ember Firelight (casts genuine orange glow on surrounding yard/drum)
    ldata = bpy.data.lights.new(name=f"{name}_EmberLight", type="POINT")
    ldata.energy = 140.0
    ldata.color = (1.0, 0.34, 0.06)
    ldata.shadow_soft_size = 0.28
    lobj = bpy.data.objects.new(name=f"{name}_EmberLight", object_data=ldata)
    lobj.location = (0.0, 0.0, drum_z + 0.12)
    coll.objects.link(lobj)
    link(lobj)

    return root


# ---------------------------------------------------------------------------
# Colorful Market Shade Umbrella (seen in real KwaMereki photo!)
# ---------------------------------------------------------------------------
def build_market_umbrella(name, loc, mats, coll):
    root = bpy.data.objects.new(name, None)
    root.location = loc
    coll.objects.link(root)

    # Pole & concrete base
    p = add_cylinder(f"{name}_Base", 0.24, 0.14, (0, 0, 0.07), segs=20, mat=mats["concrete"], coll=coll)
    p.parent = root
    pole = add_cylinder(f"{name}_Pole", 0.022, 2.55, (0, 0, 1.32), segs=14, mat=mats["steel_dark"], coll=coll)
    pole.parent = root

    # 8-panel scalloped umbrella canopy (alternating red/yellow/green panels like KwaMereki)
    segs = 8
    rad = 1.48
    z_top = 2.66
    z_rim = 2.18
    panel_mats = [mats["umb_red"], mats["umb_yellow"], mats["umb_green"], mats["umb_white"]]
    for i in range(segs):
        a0 = i * 2.0 * math.pi / segs
        a1 = (i + 1) * 2.0 * math.pi / segs
        am = 0.5 * (a0 + a1)
        bm = bmesh.new()
        v_top = bm.verts.new((0, 0, z_top))
        v_m0 = bm.verts.new((rad * 0.55 * math.cos(a0), rad * 0.55 * math.sin(a0), z_top - 0.17))
        v_m1 = bm.verts.new((rad * 0.55 * math.cos(a1), rad * 0.55 * math.sin(a1), z_top - 0.17))
        v_r0 = bm.verts.new((rad * math.cos(a0), rad * math.sin(a0), z_rim))
        v_rm = bm.verts.new((rad * 1.02 * math.cos(am), rad * 1.02 * math.sin(am), z_rim + 0.03))
        v_r1 = bm.verts.new((rad * math.cos(a1), rad * math.sin(a1), z_rim))
        bm.faces.new((v_top, v_m0, v_m1))
        bm.faces.new((v_m0, v_r0, v_rm, v_m1))
        bm.faces.new((v_m1, v_rm, v_r1))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        me = bpy.data.meshes.new(f"{name}_Panel_{i}")
        bm.to_mesh(me)
        bm.free()
        po = bpy.data.objects.new(f"{name}_Panel_{i}", me)
        coll.objects.link(po)
        po.data.materials.append(panel_mats[i % len(panel_mats)])
        po.parent = root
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

    # Materials
    tex = assets["textures"]
    mats = {
        "red_earth": make_pbr_material("RedEarth_Harare", tex["red_dirt_mud_01"], scale=(6.0, 6.0, 1.0), tint=(0.88, 0.58, 0.42), rough_mult=1.08, bump_strength=0.65),
        "concrete": make_pbr_material("ChippedConcrete", tex["chipped_concrete"], scale=(3.5, 3.5, 1.0), rough_mult=1.05, bump_strength=0.5),
        "plaster": make_pbr_material("StorefrontPlaster", tex["beige_wall_001"], scale=(2.5, 2.5, 1.0), tint=(0.98, 0.93, 0.84), rough_mult=1.0, bump_strength=0.45),
        "brick": make_pbr_material("FaceBrick", tex["brick_wall_001"], scale=(2.2, 2.2, 1.0), rough_mult=1.0, bump_strength=0.55),
        "corrugated": make_pbr_material("CorrugatedIron", tex["corrugated_iron"], scale=(2.0, 2.0, 1.0), metal=0.65, rough_mult=0.85, bump_strength=0.5),
        "corrugated_rust": make_pbr_material("RustyCorrugatedIron", tex["rusty_corrugated_iron"], scale=(2.0, 2.0, 1.0), metal=0.55, rough_mult=0.95, bump_strength=0.55),
        "steel_dark": make_pbr_material("SteelColumn", tex["metal_plate_02"], scale=(1.5, 1.5, 1.0), tint=(0.35, 0.37, 0.40), metal=0.78, rough_mult=0.65, bump_strength=0.35),
        "drum_rust": make_pbr_material("SplitDrumRust", tex["rust_coarse_01"], scale=(1.8, 1.8, 1.0), tint=(0.42, 0.32, 0.28), metal=0.62, rough_mult=0.92, bump_strength=0.6),
        "charcoal_bed": make_pbr_material("CharcoalAshBed", tex["burned_ground_01"], scale=(2.5, 2.5, 1.0), tint=(0.25, 0.24, 0.24), rough_mult=1.1, bump_strength=0.75),
        "timber": make_pbr_material("TimberPurlins", tex["dark_wooden_planks"], scale=(1.6, 1.6, 1.0), rough_mult=0.95, bump_strength=0.5),
        "counter_tile": make_pbr_material("ButcheryTiles", tex["checkered_pavement_tiles"], scale=(2.4, 2.4, 1.0), rough_mult=0.55, bump_strength=0.35),
        "grate_iron": make_simple_pbr_material("GrateIron", (0.08, 0.08, 0.085), roughness=0.58, metallic=0.85),
        "ember_glow": make_simple_pbr_material("GlowingEmbers", (0.18, 0.03, 0.01), roughness=0.85, metallic=0.0, emission=(1.0, 0.26, 0.02), emission_strength=18.0),
        "braai_meat": make_simple_pbr_material("BraaiSteak", (0.24, 0.08, 0.045), roughness=0.36, metallic=0.0),
        "boerewors": make_simple_pbr_material("Boerewors", (0.31, 0.11, 0.055), roughness=0.32, metallic=0.0),
        "stainless": make_simple_pbr_material("StainlessSteel", (0.76, 0.78, 0.80), roughness=0.26, metallic=0.92),
        "lamp_bulb": make_simple_pbr_material("WarmBulb", (1.0, 0.88, 0.65), roughness=0.2, emission=(1.0, 0.78, 0.45), emission_strength=14.0),
        "sign_fascia": make_image_sign_material("KwaMerekiFasciaSign", signs["fascia"], roughness=0.45, metallic=0.10),
        "sign_roof": make_image_sign_material("KwaMerekiRoofSign", signs["roofsign"], roughness=0.42, metallic=0.06),
        "sign_menu": make_image_sign_material("KwaMerekiMenuSign", signs["menu"], roughness=0.68, metallic=0.0),
        "umb_red": make_simple_pbr_material("UmbrellaRed", (0.72, 0.11, 0.09), roughness=0.65),
        "umb_yellow": make_simple_pbr_material("UmbrellaYellow", (0.86, 0.64, 0.08), roughness=0.65),
        "umb_green": make_simple_pbr_material("UmbrellaGreen", (0.10, 0.44, 0.18), roughness=0.65),
        "umb_white": make_simple_pbr_material("UmbrellaWhite", (0.88, 0.86, 0.80), roughness=0.65),
    }

    # 1. Harare Compacted Red-Earth Forecourt (organic micro-relief)
    bm_g = bmesh.new()
    bmesh.ops.create_grid(bm_g, x_segments=48, y_segments=42, size=1.0)
    rng = random.Random(106)
    for v in bm_g.verts:
        v.co.x *= 11.0
        v.co.y *= 9.0
        # Keep veranda footprint flat, subtle natural undulations in yard
        if v.co.y < 0.2:
            v.co.z = 0.032 * math.sin(v.co.x * 0.45) * math.cos(v.co.y * 0.55) + rng.uniform(-0.012, 0.012)
        else:
            v.co.z = 0.0
    me_g = bpy.data.meshes.new("Harare_RedEarth_Forecourt")
    bm_g.to_mesh(me_g)
    bm_g.free()
    for p in me_g.polygons:
        p.use_smooth = True
    g_obj = bpy.data.objects.new("Harare_RedEarth_Forecourt", me_g)
    g_obj.location = (0.0, -1.0, 0.0)
    coll.objects.link(g_obj)
    g_obj.data.materials.append(mats["red_earth"])
    box_uv_project(g_obj, scale=0.22)

    # Raised concrete veranda slab + front curb step
    add_beveled_box("Veranda_Concrete_Slab", (15.4, 5.2, 0.14), (0.0, 2.7, 0.07), mat=mats["concrete"], bevel_w=0.025, uv_scale=0.35, coll=coll)
    add_beveled_box("Veranda_Front_Step", (15.6, 0.42, 0.08), (0.0, 0.05, 0.04), mat=mats["concrete"], bevel_w=0.018, uv_scale=0.4, coll=coll)

    # Scorched charcoal ash earth patches beneath the 3 braai stations
    for idx, bx in enumerate((-4.2, -0.9, 2.4)):
        patch = add_cylinder(f"Braai_ScorchedPatch_{idx}", 0.92, 0.018, (bx, -2.05, 0.008), segs=24, mat=mats["charcoal_bed"], uv_scale=0.8, coll=coll)
        patch.scale = (1.25, 0.95, 1.0)

    # 2. Open-Air Gochi-Gochi Butchery Storefront (Y = +2.2 .. +5.2)
    # Rear wall & side walls
    add_beveled_box("Butchery_RearWall", (14.8, 0.28, 3.35), (0.0, 5.10, 1.80), mat=mats["plaster"], bevel_w=0.015, uv_scale=0.35, coll=coll)
    add_beveled_box("Butchery_RearDado", (14.84, 0.30, 1.05), (0.0, 5.08, 0.65), mat=mats["brick"], bevel_w=0.012, uv_scale=0.5, coll=coll)
    for sx in (-7.26, 7.26):
        add_beveled_box(f"Butchery_SideWall_{sx:.1f}", (0.28, 3.2, 3.35), (sx, 3.60, 1.80), mat=mats["plaster"], bevel_w=0.015, uv_scale=0.35, coll=coll)
        add_beveled_box(f"Butchery_SideDado_{sx:.1f}", (0.32, 3.24, 1.05), (sx, 3.60, 0.65), mat=mats["brick"], bevel_w=0.012, uv_scale=0.5, coll=coll)

    # Front service bays with brick piers, tiled butchery counters, and burglar-bar security grilles
    pier_xs = (-7.26, -3.65, -0.65, 1.35, 4.35, 7.26)
    for idx, px in enumerate(pier_xs):
        add_beveled_box(f"Storefront_Pier_{idx}", (0.36, 0.36, 3.28), (px, 2.15, 1.78), mat=mats["plaster"], bevel_w=0.015, uv_scale=0.4, coll=coll)
        add_beveled_box(f"Storefront_PierBase_{idx}", (0.40, 0.40, 1.05), (px, 2.15, 0.66), mat=mats["brick"], bevel_w=0.012, uv_scale=0.5, coll=coll)

    # Service counters in left bay (-7.1..-3.8), mid-left (-3.5..-0.8), right bays (+1.5..+7.1); doorway open at (-0.65..+1.35)
    for b_idx, (x0, x1) in enumerate(((-7.08, -3.83), (-3.47, -0.83), (1.53, 4.17), (4.53, 7.08))):
        cx = 0.5 * (x0 + x1)
        cw = x1 - x0
        add_beveled_box(f"Service_CounterWall_{b_idx}", (cw, 0.34, 1.04), (cx, 2.15, 0.66), mat=mats["brick"], bevel_w=0.012, uv_scale=0.5, coll=coll)
        add_beveled_box(f"Service_CounterTop_{b_idx}", (cw + 0.06, 0.62, 0.065), (cx, 2.15, 1.21), mat=mats["counter_tile"], bevel_w=0.01, uv_scale=0.8, coll=coll)
        # Upper security grille bars (vertical + horizontal rails, open serving gap at bottom)
        n_bars = max(5, int(cw / 0.24))
        for j in range(n_bars):
            bx = x0 + 0.14 + j * ((cw - 0.28) / max(1, n_bars - 1))
            add_cylinder(f"GrilleBar_{b_idx}_{j}", 0.010, 1.52, (bx, 2.15, 2.52), segs=8, mat=mats["steel_dark"], coll=coll)
        for hz in (1.76, 2.48, 3.22):
            add_beveled_box(f"GrilleRail_{b_idx}_{hz:.2f}", (cw, 0.025, 0.025), (cx, 2.15, hz), mat=mats["steel_dark"], bevel_w=0.003, coll=coll)

    # Stainless steel meat prep counter & cold-room door inside the butchery
    add_beveled_box("Interior_PrepTable", (4.6, 0.78, 0.92), (-3.2, 4.45, 0.60), mat=mats["stainless"], bevel_w=0.012, coll=coll)
    add_beveled_box("ColdRoom_Door", (1.28, 0.12, 2.25), (3.1, 4.92, 1.26), mat=mats["stainless"], bevel_w=0.015, coll=coll)
    add_beveled_box("ColdRoom_Handle", (0.05, 0.12, 0.32), (2.62, 4.82, 1.25), mat=mats["steel_dark"], bevel_w=0.006, coll=coll)

    # Interior warm butchery lighting
    for lx in (-4.2, 0.3, 4.4):
        ld = bpy.data.lights.new(name=f"Butchery_Light_{lx}", type="AREA")
        ld.energy = 180.0
        ld.color = (1.0, 0.88, 0.70)
        ld.size = 1.4
        lo = bpy.data.objects.new(name=f"Butchery_Light_{lx}", object_data=ld)
        lo.location = (lx, 3.6, 3.15)
        coll.objects.link(lo)

    # 3. Veranda Steel Columns, Timber Purlins & True Corrugated Iron Roof
    col_xs = (-7.2, -4.3, -1.4, 1.4, 4.3, 7.2)
    for idx, cx in enumerate(col_xs):
        add_beveled_box(f"Veranda_ColBase_{idx}", (0.28, 0.28, 0.05), (cx, 0.25, 0.165), mat=mats["steel_dark"], bevel_w=0.006, coll=coll)
        add_beveled_box(f"Veranda_Col_{idx}", (0.12, 0.12, 2.95), (cx, 0.25, 1.66), mat=mats["steel_dark"], bevel_w=0.01, coll=coll)
    # Main front steel eave beam + rear header beam
    add_beveled_box("Canopy_FrontBeam", (15.2, 0.16, 0.18), (0.0, 0.25, 3.16), mat=mats["steel_dark"], bevel_w=0.01, coll=coll)
    add_beveled_box("Canopy_RearBeam", (15.2, 0.16, 0.18), (0.0, 5.10, 3.68), mat=mats["steel_dark"], bevel_w=0.01, coll=coll)
    # Sloped steel rafters + timber purlins
    tilt = math.atan2(3.68 - 3.16, 5.10 - 0.25)  # ~6.1 deg gentle slope toward front yard
    for idx, cx in enumerate(col_xs):
        add_beveled_box(f"Canopy_Rafter_{idx}", (0.09, 5.65, 0.13), (cx, 2.62, 3.44), rot=(tilt, 0.0, 0.0), mat=mats["steel_dark"], bevel_w=0.008, coll=coll)
    for py_i, py in enumerate((0.45, 1.65, 2.85, 4.05, 5.15)):
        pz = 3.24 + (py - 0.25) * math.tan(tilt)
        add_beveled_box(f"Canopy_Purlin_{py_i}", (15.5, 0.075, 0.095), (0.0, py, pz), rot=(tilt, 0.0, 0.0), mat=mats["timber"], bevel_w=0.006, coll=coll)

    # Corrugated iron roof sheets (alternating galvanized & slightly rusted sheets for authentic Harare patchwork!)
    sheet_w = 2.62
    for s_idx in range(6):
        sx = -6.55 + s_idx * 2.62
        smat = mats["corrugated_rust"] if s_idx in (1, 4) else mats["corrugated"]
        add_corrugated_roof_sheet(
            f"Canopy_RoofSheet_{s_idx}",
            width=sheet_w + 0.08,
            depth=5.85,
            loc=(sx, 2.60, 3.55 + (s_idx % 2) * 0.006),
            tilt_rad=tilt,
            amp=0.022,
            pitch=0.115,
            mat=smat,
            coll=coll,
        )

    # Rainwater gutter & downpipe
    add_beveled_box("Canopy_Gutter", (15.6, 0.14, 0.11), (0.0, -0.32, 3.18), mat=mats["steel_dark"], bevel_w=0.008, coll=coll)
    add_cylinder("Canopy_Downpipe", 0.045, 3.05, (7.38, 0.12, 1.66), segs=14, mat=mats["steel_dark"], coll=coll)

    # 4. Iconic KwaMereki Signage (Fascia Banner + Rooftop Sign + Column Menu Board)
    add_sign_panel(
        "KwaMereki_Fascia",
        width=14.6,
        height=0.92,
        depth=0.07,
        loc=(0.0, -0.05, 3.42),
        rot=(0.0, 0.0, 0.0),
        mat_front=mats["sign_fascia"],
        mat_frame=mats["steel_dark"],
        coll=coll,
    )
    # Rooftop sign struts + elevated sign ("KWA MEREKI")
    for sx in (-2.0, 2.0):
        add_beveled_box(f"RoofSign_Strut_{sx:.1f}", (0.07, 0.07, 1.25), (sx, 0.55, 4.18), mat=mats["steel_dark"], bevel_w=0.005, coll=coll)
    add_sign_panel(
        "KwaMereki_RoofSign",
        width=4.8,
        height=1.18,
        depth=0.08,
        loc=(0.0, 0.50, 4.55),
        rot=(0.0, 0.0, 0.0),
        mat_front=mats["sign_roof"],
        mat_frame=mats["steel_dark"],
        coll=coll,
    )
    # Menu chalkboard on veranda column
    add_sign_panel(
        "KwaMereki_MenuBoard",
        width=0.82,
        height=1.02,
        depth=0.045,
        loc=(-1.4, 0.16, 1.78),
        rot=(0.0, 0.0, 0.0),
        mat_front=mats["sign_menu"],
        mat_frame=mats["timber"],
        coll=coll,
    )

    # 5. Three Split-Drum Charcoal Braai Grills with Glowing Embers
    build_split_drum_braai("Braai_Grill_Left", (-4.2, -2.05, 0.0), 0.14, mats, coll, seed=11)
    build_split_drum_braai("Braai_Grill_Center", (-0.9, -2.15, 0.0), -0.08, mats, coll, seed=22)
    build_split_drum_braai("Braai_Grill_Right", (2.4, -2.00, 0.0), -0.18, mats, coll, seed=33)

    # 6. Colorful Market Shade Umbrella over Side Seating
    build_market_umbrella("Market_Umbrella", (5.55, -2.55, 0.0), mats, coll)

    # 7. Real Poly Haven CC0 Photogrammetry 3D Models
    # Hanging industrial lamps under the canopy
    for i, lx in enumerate((-4.8, 0.0, 4.8)):
        lib.place("hanging_industrial_lamp", f"Canopy_Lamp_{i}", (lx, 1.15, 2.52), rot_z=0.0, target_height=0.68, coll=coll)
        # Warm glowing bulb inside lamp
        add_cylinder(f"Canopy_Bulb_{i}", 0.055, 0.08, (lx, 1.15, 2.66), segs=12, mat=mats["lamp_bulb"], coll=coll)
        ld = bpy.data.lights.new(name=f"Canopy_LampLight_{i}", type="POINT")
        ld.energy = 110.0
        ld.color = (1.0, 0.80, 0.50)
        ld.shadow_soft_size = 0.22
        lo = bpy.data.objects.new(name=f"Canopy_LampLight_{i}", object_data=ld)
        lo.location = (lx, 1.15, 2.48)
        coll.objects.link(lo)

    # Shaded picnic tables & benches
    _, pt1_sz = lib.place("wooden_picnic_table", "PicnicTable_Left", (-3.1, -4.65, 0.0), rot_z=0.12, target_height=0.76, coll=coll)
    _, pt2_sz = lib.place("wooden_picnic_table", "PicnicTable_Right", (1.65, -4.55, 0.0), rot_z=-0.10, target_height=0.76, coll=coll)
    lib.place("outdoor_table_chair_set_01", "Umbrella_SeatingSet", (5.55, -2.65, 0.0), rot_z=0.45, target_height=0.82, coll=coll)

    # Veranda benches
    lib.place("painted_wooden_bench", "Veranda_Bench_L", (-5.4, 1.18, 0.14), rot_z=0.0, target_height=0.82, coll=coll)
    lib.place("painted_wooden_bench", "Veranda_Bench_R", (3.0, 1.18, 0.14), rot_z=0.0, target_height=0.82, coll=coll)

    # Plastic monobloc chairs (quintessential Harare gochi-gochi!)
    chair_specs = [
        (-5.15, -3.55, 0.65),
        (-4.55, -4.45, 1.25),
        (-1.25, -4.75, -1.15),
        (0.15, -3.95, 2.45),
        (3.55, -4.25, -0.85),
        (4.25, -1.20, -2.15),
    ]
    for ci, (cx, cy, cr) in enumerate(chair_specs):
        lib.place("plastic_monobloc_chair_01", f"MonoblocChair_{ci}", (cx, cy, 0.0), rot_z=cr, target_height=0.83, coll=coll)

    # Stacked Beer / Beverage Crates (plastic_crate_01 / 02 / 03)
    crate_stacks = [
        ("plastic_crate_01", (-6.2, -0.95, 0.0), 0.18, 0.34),
        ("plastic_crate_02", (-6.2, -0.95, 0.34), 0.24, 0.34),
        ("plastic_crate_03", (-5.58, -1.02, 0.0), -0.10, 0.34),
        ("plastic_crate_01", (-5.58, -1.02, 0.34), -0.05, 0.34),
        ("plastic_crate_02", (4.85, 0.72, 0.14), 0.08, 0.34),
        ("plastic_crate_03", (4.85, 0.72, 0.48), 0.14, 0.34),
        ("plastic_crate_01", (5.48, 0.68, 0.14), -0.12, 0.34),
        ("plastic_crate_02", (-2.15, -3.75, 0.0), 0.42, 0.34),
    ]
    for ci, (ckey, cloc, crot, ch) in enumerate(crate_stacks):
        lib.place(ckey, f"Crate_{ci}", cloc, rot_z=crot, target_height=ch, coll=coll)

    # Glass Bottles on picnic tables & veranda counter
    lib.place("wine_bottles_01", "Bottles_TableLeft", (-3.05, -4.60, pt1_sz.z), rot_z=0.35, target_height=0.31, coll=coll)
    lib.place("wine_bottles_01", "Bottles_TableRight", (1.72, -4.52, pt2_sz.z), rot_z=1.55, target_height=0.31, coll=coll)
    lib.place("wine_bottles_01", "Bottles_Counter", (2.65, 2.08, 1.245), rot_z=-0.4, target_height=0.31, coll=coll)

    # Standing oil/charcoal drums, trash can, jerrycan & prep utensils
    lib.place("Barrel_01", "CharcoalDrum_L", (-6.35, -2.35, 0.0), rot_z=0.4, target_height=0.90, coll=coll)
    lib.place("Barrel_01", "CharcoalDrum_R", (3.75, -1.75, 0.0), rot_z=1.2, target_height=0.90, coll=coll)
    lib.place("metal_trash_can", "YardTrashCan", (6.55, -0.85, 0.0), rot_z=0.3, target_height=0.78, coll=coll)
    lib.place("trashbag", "TrashBag_01", (6.95, -0.55, 0.0), rot_z=0.8, target_height=0.52, coll=coll)
    lib.place("plastic_jerrycan", "HandwashJerrycan", (-5.45, -2.15, 0.0), rot_z=-0.5, target_height=0.46, coll=coll)

    # Braai & sadza prep utensils on counters
    lib.place("wooden_cutting_board", "CuttingBoard_Counter", (-2.25, 2.12, 1.245), rot_z=0.12, target_height=0.04, coll=coll)
    lib.place("brass_pan_01", "BraaiPan_Counter", (-1.55, 2.12, 1.245), rot_z=0.5, target_height=0.11, coll=coll)
    lib.place("pot_enamel_01", "SadzaPot_Counter", (-5.15, 2.12, 1.245), rot_z=-0.3, target_height=0.22, coll=coll)

    # Edge yard shrubs framing the background flanks
    lib.place("shrub_02", "EdgeShrub_L", (-8.1, 2.2, 0.0), rot_z=0.4, target_height=1.35, coll=coll)
    lib.place("shrub_02", "EdgeShrub_R", (8.2, 1.8, 0.0), rot_z=2.1, target_height=1.45, coll=coll)

    # 8. Lighting & World (Poly Haven Southern Africa HDRI + Warm Harare Late-Afternoon Sun)
    world = bpy.data.worlds.new("Harare_Afternoon_World")
    scene.world = world
    world.use_nodes = True
    world.cycles.sampling_method = 'MANUAL'
    world.cycles.sample_map_resolution = 256
    wnt = world.node_tree
    wnt.nodes.clear()
    wout = wnt.nodes.new("ShaderNodeOutputWorld")
    wbg = wnt.nodes.new("ShaderNodeBackground")
    wbg.inputs["Strength"].default_value = 0.72
    wenv = wnt.nodes.new("ShaderNodeTexEnvironment")
    wenv.image = bpy.data.images.load(assets["hdri"], check_existing=True)
    wmp = wnt.nodes.new("ShaderNodeMapping")
    wmp.inputs["Rotation"].default_value = (0.0, 0.0, math.radians(115))
    wtc = wnt.nodes.new("ShaderNodeTexCoord")
    wnt.links.new(wtc.outputs["Generated"], wmp.inputs["Vector"])
    wnt.links.new(wmp.outputs["Vector"], wenv.inputs["Vector"])
    wnt.links.new(wenv.outputs["Color"], wbg.inputs["Color"])
    wnt.links.new(wbg.outputs["Background"], wout.inputs["Surface"])

    sun_data = bpy.data.lights.new(name="Harare_Sun", type="SUN")
    sun_data.energy = 3.4
    sun_data.color = (1.0, 0.87, 0.70)
    sun_data.angle = math.radians(1.2)
    sun_obj = bpy.data.objects.new(name="Harare_Sun", object_data=sun_data)
    sun_obj.rotation_euler = (math.radians(62), math.radians(12), math.radians(-38))
    coll.objects.link(sun_obj)

    # 9. Hero Camera (3/4 view capturing braai grills, seating, crates & full KwaMereki storefront)
    cam_data = bpy.data.cameras.new(name="HeroCamera")
    cam_data.lens = 34.0
    cam_data.clip_end = 250.0
    cam_obj = bpy.data.objects.new(name="HeroCamera", object_data=cam_data)
    cam_obj.location = (-7.6, -8.8, 2.75)
    direction = Vector((0.35, 0.35, 1.55)) - cam_obj.location
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    coll.objects.link(cam_obj)
    scene.camera = cam_obj

    # 10. Cycles CPU Render Config (NO OIDN denoiser, 1280x720, 32-48 samples)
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

    # Remove hidden template objects before stats & GLB export
    tpl_coll = bpy.data.collections.get("_Templates")
    if tpl_coll is not None:
        for o in list(tpl_coll.objects):
            bpy.data.objects.remove(o, do_unlink=True)
        bpy.data.collections.remove(tpl_coll)

    # Pack generated sign images so GLB is 100% self-contained
    # GLB export embeds textures directly from disk (avoids RAM duplication)

    # Stats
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
        scene.cycles.texture_limit_render = '256'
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
        "scene": "kwamereki_braai_yard",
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
