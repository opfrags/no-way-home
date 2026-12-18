import argparse
import glob
import json
import math
import os
import subprocess
import sys
import urllib.request

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

UA = "Mozilla/5.0 (compatible; Google-Agent; +https://developers.google.com/crawling/docs/crawlers-fetchers/google-agent)"
DEFAULT_CACHE = "/working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d/intermediate/pbr_cache_a3"
DEFAULT_OUT = "/working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d/output/models/kings_cutz_barbershop.glb"
DEFAULT_PREVIEW = "/working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d/intermediate/preview_hq_kings_cutz.png"

POLYHAVEN_MODELS = [
    "BarberShopChair_01",
    "boombox",
    "Sofa_01",
    "anthurium_botany_01",
    "WoodenTable_02",
    "Shelf_01",
    "bleach_bottle",
    "all_purpose_cleaner",
    "alarm_clock_01",
]

POLYHAVEN_TEXTURES = [
    "checkered_pavement_tiles",
    "beige_wall_001",
    "brick_wall_001",
    "dark_wooden_planks",
    "metal_plate_02",
    "granite_tile",
]


def parse_args() -> argparse.Namespace:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    parser = argparse.ArgumentParser(description="Build photorealistic King's Cutz Barbershop GLB + Cycles Preview")
    parser.add_argument("--out", default=DEFAULT_OUT, help="Output .glb path")
    parser.add_argument("--preview", default=DEFAULT_PREVIEW, help="Output Cycles preview .png path")
    parser.add_argument("--cache", default=DEFAULT_CACHE, help="Poly Haven download cache directory")
    parser.add_argument("--samples", type=int, default=48, help="Cycles render samples")
    parser.add_argument("--skip-render", action="store_true", help="Skip preview render")
    return parser.parse_args(argv)


# ---------------------------------------------------------------------------
# Poly Haven Download & Cache
# ---------------------------------------------------------------------------
def fetch_json(url: str) -> dict:
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    with urllib.request.urlopen(req, timeout=25) as r:
        return json.loads(r.read().decode("utf-8"))


def download_file(url: str, dst: str) -> None:
    if os.path.exists(dst) and os.path.getsize(dst) > 0:
        return
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    tmp = dst + ".tmp"
    cmd = ["curl", "-fsSL", "--retry", "4", "--retry-delay", "1", "-A", UA, "-o", tmp, url]
    subprocess.run(cmd, check=True)
    os.replace(tmp, dst)


def ensure_polyhaven_assets(cache_dir: str) -> None:
    os.makedirs(cache_dir, exist_ok=True)
    for m in POLYHAVEN_MODELS:
        mdir = os.path.join(cache_dir, "models", m)
        meta_path = os.path.join(mdir, "_meta.json")
        if os.path.exists(meta_path):
            with open(meta_path, "r") as f:
                d = json.load(f)
        else:
            d = fetch_json(f"https://api.polyhaven.com/files/{m}")
            os.makedirs(mdir, exist_ok=True)
            with open(meta_path, "w") as f:
                json.dump(d, f)
        gltf_info = d["gltf"]["1k"]["gltf"]
        main_url = gltf_info["url"]
        download_file(main_url, os.path.join(mdir, os.path.basename(main_url)))
        for rel_path, inc in gltf_info.get("include", {}).items():
            download_file(inc["url"], os.path.join(mdir, rel_path))

    for t in POLYHAVEN_TEXTURES:
        tdir = os.path.join(cache_dir, "textures", t)
        meta_path = os.path.join(tdir, "_meta.json")
        if os.path.exists(meta_path):
            with open(meta_path, "r") as f:
                d = json.load(f)
        else:
            d = fetch_json(f"https://api.polyhaven.com/files/{t}")
            os.makedirs(tdir, exist_ok=True)
            with open(meta_path, "w") as f:
                json.dump(d, f)
        for map_key in ("Diffuse", "nor_gl", "Rough", "Metal"):
            if map_key in d and "1k" in d[map_key]:
                fmt_dict = d[map_key]["1k"]
                fmt = "jpg" if "jpg" in fmt_dict else ("png" if "png" in fmt_dict else list(fmt_dict.keys())[0])
                url = fmt_dict[fmt]["url"]
                ext = os.path.splitext(url)[1]
                download_file(url, os.path.join(tdir, f"{map_key}{ext}"))


# ---------------------------------------------------------------------------
# PBR Material Helpers
# ---------------------------------------------------------------------------
def _find_tex(tdir: str, stem: str):
    for ext in (".jpg", ".png", ".exr"):
        p = os.path.join(tdir, stem + ext)
        if os.path.exists(p):
            return p
    return None


def load_image(path: str, colorspace: str = "sRGB"):
    img = bpy.data.images.load(path, check_existing=True)
    img.colorspace_settings.name = colorspace
    return img


def make_pbr_texture_mat(
    name: str,
    cache_dir: str,
    tex_id: str,
    uv_scale=(1.0, 1.0),
    tint=None,
    tint_fac: float = 0.0,
    rough_mult: float = 1.0,
    normal_strength: float = 1.0,
    metallic_override=None,
    use_diffuse: bool = True,
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nodes = nt.nodes
    links = nt.links
    nodes.clear()

    out = nodes.new("ShaderNodeOutputMaterial")
    out.location = (600, 0)
    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (250, 0)
    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tex_coord = nodes.new("ShaderNodeTexCoord")
    tex_coord.location = (-850, 0)
    mapping = nodes.new("ShaderNodeMapping")
    mapping.location = (-650, 0)
    mapping.inputs["Scale"].default_value = (uv_scale[0], uv_scale[1], 1.0)
    links.new(tex_coord.outputs["UV"], mapping.inputs["Vector"])

    tdir = os.path.join(cache_dir, "textures", tex_id)

    diff_path = _find_tex(tdir, "Diffuse") if use_diffuse else None
    if diff_path:
        tex_diff = nodes.new("ShaderNodeTexImage")
        tex_diff.location = (-350, 260)
        tex_diff.image = load_image(diff_path, "sRGB")
        links.new(mapping.outputs["Vector"], tex_diff.inputs["Vector"])
        if tint is not None and tint_fac > 0.0:
            mix = nodes.new("ShaderNodeMixRGB")
            mix.location = (-50, 260)
            mix.blend_type = "MIX"
            mix.inputs["Fac"].default_value = tint_fac
            mix.inputs["Color2"].default_value = tint
            links.new(tex_diff.outputs["Color"], mix.inputs["Color1"])
            links.new(mix.outputs["Color"], bsdf.inputs["Base Color"])
        else:
            links.new(tex_diff.outputs["Color"], bsdf.inputs["Base Color"])
    elif tint is not None:
        bsdf.inputs["Base Color"].default_value = tint

    rough_path = _find_tex(tdir, "Rough")
    if rough_path:
        tex_rough = nodes.new("ShaderNodeTexImage")
        tex_rough.location = (-350, -20)
        tex_rough.image = load_image(rough_path, "Non-Color")
        links.new(mapping.outputs["Vector"], tex_rough.inputs["Vector"])
        if abs(rough_mult - 1.0) > 1e-3:
            math_n = nodes.new("ShaderNodeMath")
            math_n.operation = "MULTIPLY"
            math_n.use_clamp = True
            math_n.location = (-50, -20)
            math_n.inputs[1].default_value = rough_mult
            links.new(tex_rough.outputs["Color"], math_n.inputs[0])
            links.new(math_n.outputs["Value"], bsdf.inputs["Roughness"])
        else:
            links.new(tex_rough.outputs["Color"], bsdf.inputs["Roughness"])

    if metallic_override is not None:
        bsdf.inputs["Metallic"].default_value = metallic_override
    else:
        metal_path = _find_tex(tdir, "Metal")
        if metal_path:
            tex_metal = nodes.new("ShaderNodeTexImage")
            tex_metal.location = (-350, -280)
            tex_metal.image = load_image(metal_path, "Non-Color")
            links.new(mapping.outputs["Vector"], tex_metal.inputs["Vector"])
            links.new(tex_metal.outputs["Color"], bsdf.inputs["Metallic"])

    nor_path = _find_tex(tdir, "nor_gl")
    if nor_path:
        tex_nor = nodes.new("ShaderNodeTexImage")
        tex_nor.location = (-350, -540)
        tex_nor.image = load_image(nor_path, "Non-Color")
        links.new(mapping.outputs["Vector"], tex_nor.inputs["Vector"])
        nor_map = nodes.new("ShaderNodeNormalMap")
        nor_map.location = (-50, -540)
        nor_map.inputs["Strength"].default_value = normal_strength
        links.new(tex_nor.outputs["Color"], nor_map.inputs["Color"])
        links.new(nor_map.outputs["Normal"], bsdf.inputs["Normal"])

    return mat


def make_simple_mat(
    name: str,
    color=(0.8, 0.8, 0.8, 1.0),
    roughness: float = 0.4,
    metallic: float = 0.0,
    emission=None,
    emission_strength: float = 0.0,
    alpha: float = 1.0,
    transmission: float = 0.0,
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = color
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if transmission > 0.0 and "Transmission" in bsdf.inputs:
        bsdf.inputs["Transmission"].default_value = transmission
    if alpha < 1.0:
        bsdf.inputs["Alpha"].default_value = alpha
        mat.blend_method = "BLEND"
        if hasattr(mat, "shadow_method"):
            mat.shadow_method = "NONE"
    if emission is not None and emission_strength > 0.0:
        if "Emission" in bsdf.inputs:
            bsdf.inputs["Emission"].default_value = emission
        elif "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = emission
        if "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def make_helical_barber_pole_mat(name: str = "BarberPoleHelix") -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nodes = nt.nodes
    links = nt.links
    nodes.clear()

    out = nodes.new("ShaderNodeOutputMaterial")
    out.location = (650, 0)
    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (350, 0)
    bsdf.inputs["Roughness"].default_value = 0.16
    bsdf.inputs["Metallic"].default_value = 0.05
    if "Emission Strength" in bsdf.inputs:
        bsdf.inputs["Emission Strength"].default_value = 0.6
    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tc = nodes.new("ShaderNodeTexCoord")
    tc.location = (-750, 0)
    sep = nodes.new("ShaderNodeSeparateXYZ")
    sep.location = (-550, 0)
    links.new(tc.outputs["UV"], sep.inputs["Vector"])

    mul_v = nodes.new("ShaderNodeMath")
    mul_v.operation = "MULTIPLY"
    mul_v.inputs[1].default_value = 2.5
    mul_v.location = (-350, -100)
    links.new(sep.outputs["Y"], mul_v.inputs[0])

    add_uv = nodes.new("ShaderNodeMath")
    add_uv.operation = "ADD"
    add_uv.location = (-180, 0)
    links.new(sep.outputs["X"], add_uv.inputs[0])
    links.new(mul_v.outputs["Value"], add_uv.inputs[1])

    fract = nodes.new("ShaderNodeMath")
    fract.operation = "FRACT"
    fract.location = (-10, 0)
    links.new(add_uv.outputs["Value"], fract.inputs[0])

    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.location = (130, 80)
    ramp.color_ramp.interpolation = "CONSTANT"
    elems = ramp.color_ramp.elements
    elems[0].position = 0.00
    elems[0].color = (0.76, 0.04, 0.04, 1.0)
    elems[1].position = 0.25
    elems[1].color = (0.95, 0.94, 0.90, 1.0)
    e2 = elems.new(0.48)
    e2.color = (0.02, 0.34, 0.12, 1.0)
    e3 = elems.new(0.73)
    e3.color = (0.90, 0.66, 0.05, 1.0)
    links.new(fract.outputs["Value"], ramp.inputs["Fac"])
    links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    if "Emission" in bsdf.inputs:
        links.new(ramp.outputs["Color"], bsdf.inputs["Emission"])
    return mat


# ---------------------------------------------------------------------------
# Geometry Helpers
# ---------------------------------------------------------------------------
def apply_box_uv(bm: bmesh.types.BMesh, tile_size: float = 1.0) -> None:
    uv_layer = bm.loops.layers.uv.verify()
    for face in bm.faces:
        n = face.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in face.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                u, v = co.x / tile_size, co.y / tile_size
            elif ax >= ay and ax >= az:
                u, v = co.y / tile_size, co.z / tile_size
            else:
                u, v = co.x / tile_size, co.z / tile_size
            loop[uv_layer].uv = (u, v)


def add_box(
    name: str,
    center: tuple,
    size: tuple,
    mat: bpy.types.Material,
    bevel: float = 0.0,
    tile_size: float = 1.0,
    rot_euler=(0.0, 0.0, 0.0),
) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    sx, sy, sz = size
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Diagonal((sx, sy, sz, 1.0)))
    if bevel > 0.0:
        bmesh.ops.bevel(
            bm,
            geom=list(bm.edges),
            offset=bevel,
            segments=2,
            affect="EDGES",
            clamp_overlap=True,
        )
    apply_box_uv(bm, tile_size=tile_size)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = center
    obj.rotation_euler = rot_euler
    obj.data.materials.append(mat)
    bpy.context.collection.objects.link(obj)
    return obj


def add_cylinder(
    name: str,
    center: tuple,
    radius1: float,
    radius2: float,
    depth: float,
    mat: bpy.types.Material,
    segs: int = 32,
    rot_euler=(0.0, 0.0, 0.0),
    cyl_uv: bool = False,
) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segs,
        radius1=radius1,
        radius2=radius2,
        depth=depth,
    )
    if cyl_uv:
        uv_layer = bm.loops.layers.uv.verify()
        for face in bm.faces:
            for loop in face.loops:
                co = loop.vert.co
                u = (math.atan2(co.y, co.x) / (2.0 * math.pi)) + 0.5
                v = (co.z + depth * 0.5) / max(depth, 1e-4)
                loop[uv_layer].uv = (u, v)
    else:
        apply_box_uv(bm, tile_size=0.5)
    for f in bm.faces:
        f.smooth = True
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = center
    obj.rotation_euler = rot_euler
    obj.data.materials.append(mat)
    bpy.context.collection.objects.link(obj)
    return obj


def add_3d_text(
    name: str,
    text: str,
    location: tuple,
    size: float,
    extrude: float,
    mat: bpy.types.Material,
    rot_euler=(math.pi / 2.0, 0.0, 0.0),
) -> bpy.types.Object:
    font_curve = bpy.data.curves.new(type="FONT", name=name + "_curve")
    font_curve.body = text
    font_curve.size = size
    font_curve.extrude = extrude
    font_curve.bevel_depth = 0.004
    font_curve.bevel_resolution = 2
    font_curve.align_x = "CENTER"
    font_curve.align_y = "CENTER"
    obj = bpy.data.objects.new(name, font_curve)
    obj.location = location
    obj.rotation_euler = rot_euler
    bpy.context.collection.objects.link(obj)

    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.convert(target="MESH")
    obj = bpy.context.active_object
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    return obj


# ---------------------------------------------------------------------------
# Poly Haven GLTF Importer with Automatic Grounding & Placement
# ---------------------------------------------------------------------------
def import_polyhaven_model(
    cache_dir: str,
    model_id: str,
    name_prefix: str,
    location: tuple,
    rot_z_deg: float = 0.0,
    scale=(1.0, 1.0, 1.0),
) -> bpy.types.Object:
    mdir = os.path.join(cache_dir, "models", model_id)
    gltfs = glob.glob(os.path.join(mdir, "*.gltf"))
    if not gltfs:
        raise FileNotFoundError(f"No .gltf found for {model_id} in {mdir}")

    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=gltfs[0])
    new_objs = [o for o in bpy.data.objects if o not in before]

    parent = bpy.data.objects.new(name_prefix, None)
    bpy.context.collection.objects.link(parent)

    roots = [o for o in new_objs if o.parent is None]
    for r in roots:
        r.parent = parent

    if isinstance(scale, (int, float)):
        parent.scale = (scale, scale, scale)
    else:
        parent.scale = scale
    parent.rotation_euler = Euler((0.0, 0.0, math.radians(rot_z_deg)), "XYZ")
    bpy.context.view_layer.update()

    pts = []
    for o in new_objs:
        if o.type == "MESH":
            for v in o.bound_box:
                pts.append(o.matrix_world @ Vector(v))
    if pts:
        min_z = min(p.z for p in pts)
        cx = 0.5 * (min(p.x for p in pts) + max(p.x for p in pts))
        cy = 0.5 * (min(p.y for p in pts) + max(p.y for p in pts))
        parent.location = (location[0] - cx, location[1] - cy, location[2] - min_z)
    else:
        parent.location = location

    bpy.context.view_layer.update()
    return parent


# ---------------------------------------------------------------------------
# Architectural & Hero Prop Builders
# ---------------------------------------------------------------------------
def build_kings_cutz(cache_dir: str) -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)

    m_floor = make_pbr_texture_mat(
        "FloorCheckeredTiles", cache_dir, "checkered_pavement_tiles",
        uv_scale=(1.25, 1.25), rough_mult=0.60, normal_strength=0.80
    )
    m_plaster = make_pbr_texture_mat(
        "PlasterBeigeWall", cache_dir, "beige_wall_001",
        uv_scale=(0.8, 0.8), tint=(0.76, 0.72, 0.64, 1.0), tint_fac=0.25,
        rough_mult=0.95, normal_strength=0.90
    )
    m_brick = make_pbr_texture_mat(
        "ExteriorBrickWall", cache_dir, "brick_wall_001",
        uv_scale=(0.9, 0.9), rough_mult=1.0, normal_strength=1.20
    )
    m_wood_dark = make_pbr_texture_mat(
        "DarkWoodPlanks", cache_dir, "dark_wooden_planks",
        uv_scale=(1.0, 1.0), rough_mult=0.85, normal_strength=0.95
    )
    m_metal_mullion = make_pbr_texture_mat(
        "AluminumMullion", cache_dir, "metal_plate_02",
        uv_scale=(1.5, 1.5), tint=(0.12, 0.13, 0.15, 1.0), tint_fac=0.70,
        rough_mult=0.50, normal_strength=0.40, metallic_override=0.88
    )
    m_granite = make_pbr_texture_mat(
        "GraniteCounterTop", cache_dir, "granite_tile",
        uv_scale=(1.4, 1.4), tint=(0.14, 0.14, 0.15, 1.0), tint_fac=0.35,
        rough_mult=0.30, normal_strength=0.45
    )

    # Rich Zimbabwean Harare Accent Wall (deep emerald green / metallic gold / charcoal black)
    m_zim_green = make_pbr_texture_mat(
        "HarareZimGreenPlaster", cache_dir, "beige_wall_001",
        uv_scale=(0.9, 0.9), tint=(0.015, 0.22, 0.08, 1.0), tint_fac=0.95,
        rough_mult=0.82, normal_strength=1.0
    )
    m_zim_gold_wall = make_pbr_texture_mat(
        "HarareZimGoldBand", cache_dir, "beige_wall_001",
        uv_scale=(1.0, 1.0), tint=(0.78, 0.52, 0.04, 1.0), tint_fac=0.94,
        rough_mult=0.45, normal_strength=0.55, metallic_override=0.50
    )
    m_zim_black_wall = make_pbr_texture_mat(
        "HarareZimBlackDado", cache_dir, "beige_wall_001",
        uv_scale=(0.9, 0.9), tint=(0.025, 0.025, 0.03, 1.0), tint_fac=0.96,
        rough_mult=0.75, normal_strength=0.75
    )

    m_mirror = make_simple_mat("TrueMirrorGlass", (0.95, 0.97, 0.99, 1.0), roughness=0.02, metallic=1.0)
    m_gold_frame = make_simple_mat("BeveledGoldFrame", (0.85, 0.62, 0.10, 1.0), roughness=0.20, metallic=0.92)
    m_brass = make_simple_mat("PolishedBrass", (0.84, 0.62, 0.14, 1.0), roughness=0.18, metallic=0.95)
    m_chrome = make_simple_mat("PolishedChrome", (0.90, 0.92, 0.95, 1.0), roughness=0.08, metallic=0.98)
    m_cabinet = make_simple_mat("CabinetCharcoal", (0.055, 0.06, 0.07, 1.0), roughness=0.38, metallic=0.05)
    m_socket_white = make_simple_mat("SocketPlateWhite", (0.88, 0.88, 0.85, 1.0), roughness=0.32)
    m_glass = make_simple_mat("StorefrontGlass", (0.88, 0.95, 0.98, 1.0), roughness=0.015, metallic=0.0, alpha=0.10, transmission=0.94)
    m_pole_glass = make_simple_mat("BarberPoleGlass", (0.94, 0.98, 1.0, 1.0), roughness=0.02, metallic=0.0, alpha=0.14, transmission=0.94)
    m_pole_helix = make_helical_barber_pole_mat("BarberPoleHelix")
    m_sign_gold_glow = make_simple_mat(
        "SignGoldEmissive", (0.95, 0.72, 0.10, 1.0), roughness=0.20, metallic=0.65,
        emission=(1.0, 0.74, 0.14, 1.0), emission_strength=4.5
    )
    m_led_bar = make_simple_mat(
        "ZesaEmergencyLED", (0.98, 0.94, 0.82, 1.0), roughness=0.15,
        emission=(1.0, 0.92, 0.76, 1.0), emission_strength=6.0
    )
    m_vanity_led = make_simple_mat(
        "MirrorVanityLED", (1.0, 0.90, 0.72, 1.0), roughness=0.15,
        emission=(1.0, 0.88, 0.65, 1.0), emission_strength=4.5
    )
    m_cutaway_cap = make_simple_mat("CutawayCap", (0.08, 0.08, 0.09, 1.0), roughness=0.55)
    m_terracotta = make_simple_mat("CeramicPlanter", (0.55, 0.22, 0.12, 1.0), roughness=0.40)
    m_soil = make_simple_mat("PottingSoil", (0.06, 0.04, 0.025, 1.0), roughness=0.95)
    m_towel_white = make_simple_mat("BarberTowelWhite", (0.90, 0.89, 0.86, 1.0), roughness=0.85)
    m_towel_gold = make_simple_mat("BarberTowelGold", (0.78, 0.54, 0.08, 1.0), roughness=0.82)
    m_sidewalk = make_pbr_texture_mat(
        "SidewalkConcrete", cache_dir, "granite_tile",
        uv_scale=(0.7, 0.7), tint=(0.38, 0.36, 0.34, 1.0), tint_fac=0.55,
        rough_mult=1.25, normal_strength=0.65
    )

    # 1. FLOOR, SIDEWALK APRON & ARCHITECTURAL SHELL (8.0m x 6.5m x 3.2m)
    add_box("BarbershopFloor", (0.0, 0.0, -0.06), (8.0, 6.5, 0.12), m_floor, tile_size=1.25)
    add_box("ExteriorSidewalkApron", (0.0, -3.85, -0.08), (8.6, 1.2, 0.14), m_sidewalk, bevel=0.01, tile_size=1.5)

    add_box("BackWall", (0.0, 3.15, 1.60), (8.0, 0.20, 3.20), m_plaster, tile_size=1.6)
    add_box("BackWallBaseboard", (0.0, 3.04, 0.06), (7.6, 0.025, 0.12), m_wood_dark, bevel=0.004)

    # Left Wall: Bold Harare Zimbabwe Green / Gold / Black Accent Wall
    add_box("AccentBlackBase", (-3.90, 0.0, 0.54), (0.20, 6.50, 1.08), m_zim_black_wall, tile_size=1.5)
    add_box("AccentGoldBand", (-3.89, 0.0, 1.21), (0.20, 6.50, 0.26), m_zim_gold_wall, bevel=0.005, tile_size=1.5)
    add_box("AccentGreenUpper", (-3.90, 0.0, 2.27), (0.20, 6.50, 1.86), m_zim_green, tile_size=1.5)
    add_box("AccentTrimLower", (-3.79, 0.0, 1.08), (0.03, 6.30, 0.03), m_gold_frame, bevel=0.004)
    add_box("AccentTrimUpper", (-3.79, 0.0, 1.34), (0.03, 6.30, 0.03), m_gold_frame, bevel=0.004)
    add_box("LeftWallCrownMolding", (-3.78, 0.0, 3.14), (0.05, 6.30, 0.10), m_cabinet, bevel=0.006)
    add_box("LeftWallExtBrick", (-4.02, 0.0, 1.60), (0.06, 6.50, 3.20), m_brick, tile_size=1.4)

    # Right Wall (Cutaway along waiting area)
    add_box("RightWallBackSection", (3.90, 2.45, 1.60), (0.20, 1.60, 3.20), m_plaster, tile_size=1.6)
    add_box("RightWallCutawayLow", (3.90, -0.75, 0.45), (0.20, 4.80, 0.90), m_plaster, tile_size=1.6)
    add_box("RightWallCutawayCap", (3.90, -0.75, 0.91), (0.22, 4.82, 0.025), m_cutaway_cap, bevel=0.004)
    add_box("RightWallBaseboard", (3.79, -0.75, 0.06), (0.025, 4.70, 0.12), m_wood_dark, bevel=0.004)

    # Cutaway Ceiling (back strip over backroom + exposed left ceiling beams)
    add_box("CeilingBackStrip", (0.0, 2.45, 3.24), (8.0, 1.60, 0.10), m_plaster, tile_size=1.8)
    add_box("CeilingCutawayEdgeCap", (0.0, 1.65, 3.24), (8.0, 0.04, 0.11), m_cutaway_cap)
    for y_beam in (-2.95, -1.50, 0.0, 1.55):
        add_box(f"CeilingBeam_{y_beam:.1f}", (-2.65, y_beam, 3.12), (2.45, 0.10, 0.14), m_wood_dark, bevel=0.006)
    add_box("CeilingSideBeamLeft", (-3.76, -0.70, 3.12), (0.14, 4.85, 0.14), m_wood_dark, bevel=0.006)

    # 2. BACK-ROOM STASH / MEETING PARTITION & PANELED WOODEN DOOR (seamless overlaps)
    add_box("BackroomPartitionLeft", (1.28, 1.75, 1.60), (0.90, 0.18, 3.20), m_plaster, tile_size=1.5)
    add_box("BackroomPartitionRight", (3.26, 1.75, 1.60), (1.20, 0.18, 3.20), m_plaster, tile_size=1.5)
    add_box("BackroomPartitionHeader", (2.20, 1.75, 2.70), (1.10, 0.18, 1.02), m_plaster, tile_size=1.5)
    add_box("BackroomSideWall", (0.85, 2.45, 1.60), (0.16, 1.56, 3.20), m_plaster, tile_size=1.5)

    add_box("DoorFrameLeft", (1.71, 1.75, 1.10), (0.06, 0.22, 2.20), m_wood_dark, bevel=0.004)
    add_box("DoorFrameRight", (2.69, 1.75, 1.10), (0.06, 0.22, 2.20), m_wood_dark, bevel=0.004)
    add_box("DoorFrameTop", (2.20, 1.75, 2.20), (1.04, 0.22, 0.06), m_wood_dark, bevel=0.004)
    add_box("BackroomDoorLeaf", (2.20, 1.74, 1.09), (0.92, 0.055, 2.16), m_wood_dark, bevel=0.005, tile_size=0.9)
    for px in (2.00, 2.40):
        for pz, ph in ((0.58, 0.72), (1.54, 0.88)):
            add_box(f"DoorPanel_{px:.1f}_{pz:.1f}", (px, 1.708, pz), (0.30, 0.018, ph), m_wood_dark, bevel=0.006, tile_size=0.6)
    add_box("DoorLockPlate", (2.56, 1.698, 1.02), (0.045, 0.01, 0.16), m_brass, bevel=0.002)
    add_cylinder("DoorHandleSpindle", (2.56, 1.675, 1.04), 0.012, 0.012, 0.05, m_brass, rot_euler=(math.pi / 2, 0, 0))
    add_box("DoorHandleLever", (2.51, 1.652, 1.04), (0.12, 0.016, 0.022), m_brass, bevel=0.005)

    # 3. GRANITE BARBER COUNTER, RECESSED DRAWERS, POWER SOCKETS & 3 GOLD MIRRORS
    add_box("BarberCounterBody", (-3.50, 0.0, 0.44), (0.56, 5.10, 0.88), m_cabinet, bevel=0.006)
    add_box("BarberCounterKickplate", (-3.26, 0.0, 0.05), (0.12, 5.06, 0.10), m_metal_mullion)
    add_box("BarberCounterGraniteTop", (-3.48, 0.0, 0.905), (0.64, 5.20, 0.05), m_granite, bevel=0.006, tile_size=0.8)
    add_box("BarberCounterBacksplash", (-3.77, 0.0, 0.99), (0.04, 5.18, 0.12), m_granite, bevel=0.003, tile_size=0.8)

    station_ys = (-1.75, 0.0, 1.75)
    for idx, sy in enumerate(station_ys):
        for d_idx, dz in enumerate((0.72, 0.50)):
            add_box(f"DrawerFront_{idx}_{d_idx}", (-3.21, sy, dz), (0.025, 1.10, 0.18), m_wood_dark, bevel=0.005, tile_size=0.7)
            add_box(f"DrawerHandle_{idx}_{d_idx}", (-3.185, sy, dz), (0.02, 0.24, 0.016), m_chrome, bevel=0.003)
        add_box(f"CabinetDoorA_{idx}", (-3.21, sy - 0.28, 0.24), (0.025, 0.53, 0.30), m_cabinet, bevel=0.004)
        add_box(f"CabinetDoorB_{idx}", (-3.21, sy + 0.28, 0.24), (0.025, 0.53, 0.30), m_cabinet, bevel=0.004)

        sock_y = sy + 0.62
        add_box(f"PowerSocketPlate_{idx}", (-3.785, sock_y, 1.02), (0.016, 0.14, 0.085), m_socket_white, bevel=0.002)
        for ox in (-0.032, 0.032):
            add_box(f"SocketSlot_{idx}_{ox:.2f}", (-3.775, sock_y + ox, 1.02), (0.006, 0.022, 0.028), m_cabinet)

        mz = 1.92
        mw, mh = 1.08, 1.18
        frame_t = 0.055
        add_box(f"MirrorFrameTop_{idx}", (-3.76, sy, mz + mh * 0.5), (0.055, mw + frame_t * 2, frame_t), m_gold_frame, bevel=0.008)
        add_box(f"MirrorFrameBot_{idx}", (-3.76, sy, mz - mh * 0.5), (0.055, mw + frame_t * 2, frame_t), m_gold_frame, bevel=0.008)
        add_box(f"MirrorFrameL_{idx}", (-3.76, sy - mw * 0.5 - frame_t * 0.5, mz), (0.055, frame_t, mh), m_gold_frame, bevel=0.008)
        add_box(f"MirrorFrameR_{idx}", (-3.76, sy + mw * 0.5 + frame_t * 0.5, mz), (0.055, frame_t, mh), m_gold_frame, bevel=0.008)
        add_box(f"MirrorGlass_{idx}", (-3.77, sy, mz), (0.015, mw, mh), m_mirror)
        add_box(f"MirrorLightHousing_{idx}", (-3.72, sy, mz + mh * 0.5 + 0.11), (0.09, 0.72, 0.035), m_cabinet, bevel=0.004)
        add_box(f"MirrorLightDiffuser_{idx}", (-3.70, sy, mz + mh * 0.5 + 0.09), (0.05, 0.66, 0.012), m_vanity_led)

    for t_i, (ty, tz, tmat) in enumerate([
        (-0.88, 0.945, m_towel_white), (-0.88, 0.985, m_towel_gold), (-0.88, 1.025, m_towel_white),
        (0.88, 0.945, m_towel_white), (0.88, 0.985, m_towel_white),
    ]):
        add_box(f"FoldedTowel_{t_i}", (-3.45, ty, tz), (0.28, 0.22, 0.036), tmat, bevel=0.010)

    # 4. STOREFRONT (BRICK PIERS, ALUMINUM MULLIONS, GLASS, SIGNBOARD & BARBER POLE)
    add_box("FrontPierLeft", (-3.65, -3.15, 1.60), (0.70, 0.34, 3.20), m_brick, bevel=0.008, tile_size=1.3)
    add_box("FrontPierRight", (3.65, -3.15, 0.85), (0.70, 0.34, 1.70), m_brick, bevel=0.008, tile_size=1.3)
    add_box("FrontPierRightCap", (3.65, -3.15, 1.71), (0.72, 0.36, 0.03), m_cutaway_cap, bevel=0.004)
    add_box("FrontBulkheadLeft", (-2.12, -3.15, 0.32), (2.36, 0.26, 0.64), m_brick, bevel=0.006, tile_size=1.3)
    add_box("FrontBulkheadRight", (2.12, -3.15, 0.32), (2.36, 0.26, 0.64), m_brick, bevel=0.006, tile_size=1.3)
    add_box("WindowSillLeft", (-2.12, -3.15, 0.655), (2.40, 0.32, 0.04), m_granite, bevel=0.005)
    add_box("WindowSillRight", (2.12, -3.15, 0.655), (2.40, 0.32, 0.04), m_granite, bevel=0.005)

    # Transom bar spans left pier through center entrance (cutaway cleanly on right)
    add_box("StorefrontTransomBar", (-1.18, -3.15, 2.52), (4.32, 0.14, 0.10), m_metal_mullion, bevel=0.005)
    for mx in (-3.28, -2.12, -0.94, 0.94):
        add_box(f"MullionV_{mx:.2f}", (mx, -3.15, 1.59), (0.065, 0.10, 1.86), m_metal_mullion, bevel=0.004)
    for mx in (2.12, 3.28):
        add_box(f"MullionV_{mx:.2f}", (mx, -3.15, 1.16), (0.065, 0.10, 1.00), m_metal_mullion, bevel=0.004)
    add_box("EntryDoorFrameL", (-0.94, -3.15, 1.26), (0.07, 0.12, 2.52), m_metal_mullion, bevel=0.004)
    add_box("EntryDoorFrameR", (0.94, -3.15, 1.26), (0.07, 0.12, 2.52), m_metal_mullion, bevel=0.004)
    add_box("StoreWindowGlassL", (-2.12, -3.15, 1.59), (2.30, 0.008, 1.82), m_glass)
    add_box("StoreWindowGlassR", (2.12, -3.15, 1.16), (2.30, 0.008, 0.96), m_glass)
    add_box("EntryDoorGlass", (0.0, -3.15, 1.28), (1.76, 0.008, 2.30), m_glass)
    add_box("EntryDoorKickplate", (0.0, -3.15, 0.14), (1.80, 0.05, 0.24), m_metal_mullion, bevel=0.004)
    add_box("EntryDoorPushBar", (0.0, -3.22, 1.02), (1.42, 0.04, 0.04), m_chrome, bevel=0.005)

    # Illuminated Exterior "KING'S CUTZ" Fascia Signboard (centered over left+entry storefront)
    sign_cx = -1.42
    add_box("SignFasciaHousing", (sign_cx, -3.32, 2.92), (4.85, 0.22, 0.66), m_cabinet, bevel=0.012)
    add_box("SignFasciaGreenTrim", (sign_cx, -3.43, 2.92), (4.62, 0.03, 0.54), m_zim_green, bevel=0.005)
    add_box("SignFasciaGoldBorderTop", (sign_cx, -3.445, 3.18), (4.66, 0.025, 0.035), m_sign_gold_glow, bevel=0.004)
    add_box("SignFasciaGoldBorderBot", (sign_cx, -3.445, 2.66), (4.66, 0.025, 0.035), m_sign_gold_glow, bevel=0.004)
    add_3d_text(
        "KingsCutzSignText",
        "KING'S CUTZ",
        location=(sign_cx, -3.465, 2.96),
        size=0.38,
        extrude=0.022,
        mat=m_sign_gold_glow,
        rot_euler=(math.pi / 2.0, 0.0, 0.0),
    )
    add_3d_text(
        "KingsCutzSubText",
        "HARARE  •  AVENUES",
        location=(sign_cx, -3.460, 2.74),
        size=0.11,
        extrude=0.008,
        mat=m_chrome,
        rot_euler=(math.pi / 2.0, 0.0, 0.0),
    )

    # Classic Rotating Helical-Striped Glass Barber Pole
    pole_x, pole_y, pole_z = -1.12, -3.46, 1.72
    add_box("BarberPoleWallMount", (pole_x, -3.28, pole_z), (0.12, 0.16, 0.62), m_chrome, bevel=0.006)
    add_box("BarberPoleBracketTop", (pole_x, -3.38, pole_z + 0.34), (0.08, 0.22, 0.04), m_chrome, bevel=0.004)
    add_box("BarberPoleBracketBot", (pole_x, -3.38, pole_z - 0.34), (0.08, 0.22, 0.04), m_chrome, bevel=0.004)
    add_cylinder("BarberPoleHelixCore", (pole_x, pole_y, pole_z), 0.082, 0.082, 0.64, m_pole_helix, segs=36, cyl_uv=True)
    add_cylinder("BarberPoleGlassSleeve", (pole_x, pole_y, pole_z), 0.105, 0.105, 0.66, m_pole_glass, segs=36)
    add_cylinder("BarberPoleCapTop", (pole_x, pole_y, pole_z + 0.36), 0.118, 0.095, 0.09, m_chrome, segs=32)
    add_cylinder("BarberPoleCapBot", (pole_x, pole_y, pole_z - 0.36), 0.095, 0.118, 0.09, m_chrome, segs=32)
    add_cylinder("BarberPoleFinialTop", (pole_x, pole_y, pole_z + 0.44), 0.055, 0.015, 0.09, m_gold_frame, segs=24)
    add_cylinder("BarberPoleFinialBot", (pole_x, pole_y, pole_z - 0.44), 0.015, 0.055, 0.09, m_gold_frame, segs=24)

    # 5. OVERHEAD ZESA EMERGENCY LED LIGHT BAR
    add_box("ZesaLightHousing", (-2.25, 0.0, 2.86), (0.14, 4.20, 0.055), m_socket_white, bevel=0.005)
    add_box("ZesaLightDiffuser", (-2.25, 0.0, 2.828), (0.10, 4.08, 0.018), m_led_bar)
    for ry in (-1.50, 1.55):
        add_cylinder(f"ZesaRod_{ry:.1f}", (-2.25, ry, 2.99), 0.008, 0.008, 0.26, m_chrome, segs=12)

    # 6. CERAMIC PLANTER POT FOR REAL ANTHURIUM PLANT (visible inside storefront)
    pot_x, pot_y = 2.15, -2.25
    add_cylinder("PlanterPotBody", (pot_x, pot_y, 0.24), 0.24, 0.32, 0.48, m_terracotta, segs=32)
    add_cylinder("PlanterPotGoldRim", (pot_x, pot_y, 0.46), 0.33, 0.33, 0.04, m_gold_frame, segs=32)
    add_cylinder("PlanterPotSoil", (pot_x, pot_y, 0.44), 0.29, 0.29, 0.04, m_soil, segs=24)

    # 7. REAL POLY HAVEN CC0 PHOTOGRAMMETRY 3D MODELS
    chair_angles = (-90.0, -82.0, -90.0)
    for idx, (sy, ang) in enumerate(zip(station_ys, chair_angles)):
        import_polyhaven_model(
            cache_dir, "BarberShopChair_01", f"BarberChair_{idx + 1}",
            location=(-2.20, sy, 0.0), rot_z_deg=ang, scale=1.0
        )

    import_polyhaven_model(
        cache_dir, "Sofa_01", "WaitingSofa_01",
        location=(3.10, -0.70, 0.0), rot_z_deg=-90.0, scale=1.05
    )

    import_polyhaven_model(
        cache_dir, "WoodenTable_02", "BoomboxSideTable",
        location=(3.05, 0.85, 0.0), rot_z_deg=-90.0, scale=(2.5, 1.5, 1.45)
    )

    import_polyhaven_model(
        cache_dir, "boombox", "AvenuesBoombox",
        location=(3.05, 0.85, 0.606), rot_z_deg=-108.0, scale=1.0
    )

    import_polyhaven_model(
        cache_dir, "anthurium_botany_01", "StorefrontAnthurium",
        location=(pot_x, pot_y, 0.45), rot_z_deg=35.0, scale=(0.42, 0.42, 0.85)
    )

    import_polyhaven_model(
        cache_dir, "Shelf_01", "SupplyShelf_01",
        location=(-0.85, 2.86, 0.0), rot_z_deg=0.0, scale=1.0
    )

    import_polyhaven_model(
        cache_dir, "all_purpose_cleaner", "SprayBottle_Station1",
        location=(-3.48, -2.28, 0.93), rot_z_deg=-55.0, scale=0.88
    )
    import_polyhaven_model(
        cache_dir, "bleach_bottle", "BarberSolution_Station2",
        location=(-3.48, 0.52, 0.93), rot_z_deg=-110.0, scale=0.85
    )
    import_polyhaven_model(
        cache_dir, "all_purpose_cleaner", "SprayBottle_Station3",
        location=(-3.48, 2.25, 0.93), rot_z_deg=-70.0, scale=0.88
    )
    import_polyhaven_model(
        cache_dir, "alarm_clock_01", "CounterClock",
        location=(-3.48, -0.52, 0.93), rot_z_deg=-90.0, scale=1.0
    )
    import_polyhaven_model(
        cache_dir, "bleach_bottle", "ShelfBottle_01",
        location=(-1.05, 2.85, 1.04), rot_z_deg=-15.0, scale=0.90
    )
    import_polyhaven_model(
        cache_dir, "all_purpose_cleaner", "ShelfSpray_01",
        location=(-0.65, 2.85, 1.04), rot_z_deg=20.0, scale=0.90
    )


# ---------------------------------------------------------------------------
# Cycles Lighting, Camera & Preview Render (Calibrated Exposure & Studio Daylight)
# ---------------------------------------------------------------------------
def setup_lighting_and_render(preview_path: str, samples: int = 48) -> None:
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.025
    scene.cycles.sample_clamp_indirect = 5.0
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 8
    scene.cycles.diffuse_bounces = 4
    scene.cycles.glossy_bounces = 4
    scene.cycles.transmission_bounces = 6
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 720
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"

    scene.view_settings.view_transform = "Filmic"
    scene.view_settings.look = "Medium High Contrast"
    scene.view_settings.exposure = -0.35

    # Clean Studio Daylight World (rich colors, zero blowout)
    world = bpy.data.worlds.new("HarareStudioWorld")
    scene.world = world
    world.use_nodes = True
    wnodes = world.node_tree.nodes
    wlinks = world.node_tree.links
    wnodes.clear()
    wout = wnodes.new("ShaderNodeOutputWorld")
    bg = wnodes.new("ShaderNodeBackground")
    bg.inputs["Color"].default_value = (0.14, 0.16, 0.19, 1.0)
    bg.inputs["Strength"].default_value = 0.45
    wlinks.new(bg.outputs["Background"], wout.inputs["Surface"])

    # Warm Harare Sun Light (angled from front-right so both storefront & interior cast crisp shadows)
    sun_d = bpy.data.lights.new("HarareSun", type="SUN")
    sun_d.energy = 2.6
    sun_d.angle = math.radians(1.8)
    sun_d.color = (1.0, 0.96, 0.88)
    sun_o = bpy.data.objects.new("HarareSun", sun_d)
    sun_o.rotation_euler = Euler((math.radians(48.0), math.radians(10.0), math.radians(32.0)), "XYZ")
    bpy.context.collection.objects.link(sun_o)

    def add_area_light(name, loc, rot_deg, energy, size_x, size_y, color=(1.0, 0.93, 0.80)):
        ld = bpy.data.lights.new(name=name, type="AREA")
        ld.energy = energy
        ld.shape = "RECTANGLE"
        ld.size = size_x
        ld.size_y = size_y
        ld.color = color
        lo = bpy.data.objects.new(name, ld)
        lo.location = loc
        lo.rotation_euler = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ")
        bpy.context.collection.objects.link(lo)
        return lo

    # Warm interior ceiling strip light over cutting stations
    add_area_light("InteriorStripLight", (-2.0, 0.0, 2.75), (0, 0, 0), 180.0, 0.5, 4.4, (1.0, 0.92, 0.78))
    # Soft warm interior fill over waiting area & backroom door
    add_area_light("InteriorCenterFill", (1.1, 0.1, 3.0), (0, -10, 0), 140.0, 2.4, 2.8, (1.0, 0.95, 0.88))
    # Subtle storefront rim fill
    add_area_light("StorefrontFill", (-2.5, -6.8, 3.2), (65, 0, -20), 190.0, 3.0, 2.0, (0.94, 0.97, 1.0))

    # Elevated 3/4 Cutaway Camera: positioned right-front-high so ALL 3 barber chairs, mirrors,
    # green/gold/black accent wall, sofa, boombox, plant, backroom door, signboard & barber pole are clearly visible!
    cam_data = bpy.data.cameras.new("PreviewCamera")
    cam_data.lens = 28.0
    cam_data.clip_end = 100.0
    cam_obj = bpy.data.objects.new("PreviewCamera", cam_data)
    cam_obj.location = (6.85, -6.65, 5.55)
    target = Vector((-0.85, 0.05, 1.05))
    direction = target - cam_obj.location
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    bpy.context.collection.objects.link(cam_obj)
    scene.camera = cam_obj

    os.makedirs(os.path.dirname(preview_path), exist_ok=True)
    scene.render.filepath = preview_path
    try:
        bpy.ops.render.render(write_still=True)
    except RuntimeError as exc:
        if "OpenImageDenoiser" in str(exc) or "denoise" in str(exc).lower():
            print(f"[RENDER] OpenImageDenoiser unavailable in this Blender build; rendering at {samples} samples without OIDN.")
            scene.cycles.use_denoising = False
            scene.cycles.samples = samples
            bpy.ops.render.render(write_still=True)
        else:
            raise


def report_scene_stats() -> tuple:
    verts = 0
    faces = 0
    mesh_objs = 0
    for obj in bpy.data.objects:
        if obj.type == "MESH":
            mesh_objs += 1
            verts += len(obj.data.vertices)
            faces += len(obj.data.polygons)
    return mesh_objs, verts, faces


def main() -> None:
    args = parse_args()
    out_path = os.path.abspath(args.out)
    preview_path = os.path.abspath(args.preview)
    cache_dir = os.path.abspath(args.cache)

    ensure_polyhaven_assets(cache_dir)
    build_kings_cutz(cache_dir)

    mesh_objs, verts, faces = report_scene_stats()
    print(f"[STATS] MeshObjects={mesh_objs} Vertices={verts} Faces={faces}")

    bpy.ops.file.pack_all()
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        export_apply=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
    )
    print(f"[EXPORT] Saved GLB to {out_path}")

    if not args.skip_render:
        setup_lighting_and_render(preview_path, samples=args.samples)
        print(f"[RENDER] Saved Cycles preview to {preview_path}")


if __name__ == "__main__":
    main()
