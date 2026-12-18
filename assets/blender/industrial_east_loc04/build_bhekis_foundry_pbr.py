#!/usr/bin/env python3
"""
LOC-04: Bheki's Foundry — Msasa / Graniteside Heavy Industrial Foundry (Harare, Zimbabwe)
Photorealistic Blender 3.4.1 Cycles PBR scene builder & GLB exporter.

Downloads real Poly Haven CC0 2K PBR textures, Highveld HDRI, and 3D glTF models
into an isolated cache directory, builds authentic Harare industrial architecture
(facebrick lower walls, real 3D corrugated IBR steel cladding & roof, skylight strips,
gutters/downpipes, rolled-up shutter doors, clerestory windows with burglar bars,
overhead yellow/black bridge crane, glowing forge/crucible hearth, welding benches,
gas cylinder rack, stacked I-beams/rebar, concrete apron with oil stains & drainage
grate, hazard bollards, red-earth Harare verge with golden grass, precast durawall,
and weathered "BHEKI'S FOUNDRY — MSASA" painted steel sign), renders 1280x720 Cycles
preview, and exports a packed .glb asset.
"""

import os
import sys
import math
import json
import random
import urllib.request
import urllib.error
import subprocess
from pathlib import Path

import bpy
import bmesh
from mathutils import Vector, Matrix, Euler

from PIL import Image, ImageDraw, ImageFont, ImageFilter

# =============================================================================
# PATHS & CONFIGURATION
# =============================================================================
OUTPUT_GLB = "/working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d/output/loc04/bhekis_foundry.glb"
OUTPUT_PNG = "/working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d/output/loc04/preview_loc04_bhekis_foundry.png"
CACHE_DIR = Path("/tmp/pbr_cache_v2_loc04_foundry")
TEX_CACHE = CACHE_DIR / "textures"
MOD_CACHE = CACHE_DIR / "models"
HDRI_CACHE = CACHE_DIR / "hdri"
GEN_TEX_DIR = CACHE_DIR / "generated"

USER_AGENT = "Mozilla/5.0 (compatible; Google-Agent; +https://developers.google.com/crawling/docs/crawlers-fetchers/google-agent)"

for d in (TEX_CACHE, MOD_CACHE, HDRI_CACHE, GEN_TEX_DIR, Path(OUTPUT_GLB).parent, Path(OUTPUT_PNG).parent):
    d.mkdir(parents=True, exist_ok=True)

random.seed(404)


# =============================================================================
# POLY HAVEN DOWNLOAD & CACHE UTILITIES
# =============================================================================
def fetch_json(url: str) -> dict:
    cache_key = url.replace("https://", "").replace("/", "_").replace("?", "_") + ".json"
    cache_file = CACHE_DIR / cache_key
    if cache_file.exists() and cache_file.stat().st_size > 10:
        with open(cache_file, "r", encoding="utf-8") as f:
            return json.load(f)
    cmd = ["curl", "-sS", "-L", "--retry", "3", "--retry-delay", "1", "-A", USER_AGENT, url]
    out = subprocess.check_output(cmd, timeout=45)
    data = json.loads(out.decode("utf-8"))
    with open(cache_file, "w", encoding="utf-8") as f:
        json.dump(data, f)
    return data


def download_file(url: str, dest: Path) -> Path:
    if dest.exists() and dest.stat().st_size > 100:
        return dest
    dest.parent.mkdir(parents=True, exist_ok=True)
    tmp = dest.with_suffix(dest.suffix + ".part")
    cmd = ["curl", "-sS", "-L", "--retry", "3", "--retry-delay", "1", "-A", USER_AGENT, "-o", str(tmp), url]
    subprocess.check_call(cmd, timeout=120)
    tmp.replace(dest)
    return dest


def download_polyhaven_texture(asset_id: str, res: str = "2k") -> dict:
    """Download Diffuse, Rough, nor_gl maps for a Poly Haven texture asset."""
    data = fetch_json(f"https://api.polyhaven.com/files/{asset_id}")
    asset_dir = TEX_CACHE / asset_id
    asset_dir.mkdir(parents=True, exist_ok=True)
    result = {}

    for map_key, out_name in [("Diffuse", "diff"), ("Rough", "rough"), ("nor_gl", "nor_gl"), ("AO", "ao")]:
        if map_key not in data:
            continue
        res_block = data[map_key]
        chosen_res = res if res in res_block else ("1k" if "1k" in res_block else next(iter(res_block.keys())))
        fmt_block = res_block[chosen_res]
        chosen_fmt = "jpg" if "jpg" in fmt_block else ("png" if "png" in fmt_block else next(iter(fmt_block.keys())))
        url = fmt_block[chosen_fmt]["url"]
        dest = asset_dir / f"{asset_id}_{out_name}_{chosen_res}.{chosen_fmt}"
        download_file(url, dest)
        result[out_name] = str(dest)
    return result


def download_polyhaven_hdri(asset_id: str = "kloofendal_48d_partly_cloudy_puresky", res: str = "2k") -> str:
    data = fetch_json(f"https://api.polyhaven.com/files/{asset_id}")
    hdri_block = data["hdri"]
    chosen_res = res if res in hdri_block else next(iter(hdri_block.keys()))
    fmt_block = hdri_block[chosen_res]
    chosen_fmt = "exr" if "exr" in fmt_block else ("hdr" if "hdr" in fmt_block else next(iter(fmt_block.keys())))
    url = fmt_block[chosen_fmt]["url"]
    dest = HDRI_CACHE / f"{asset_id}_{chosen_res}.{chosen_fmt}"
    download_file(url, dest)
    return str(dest)


def download_polyhaven_model(asset_id: str, res: str = "1k") -> str:
    """Download a Poly Haven glTF model and all its included bin/texture files."""
    data = fetch_json(f"https://api.polyhaven.com/files/{asset_id}")
    gltf_block = data["gltf"]
    chosen_res = res if res in gltf_block else ("2k" if "2k" in gltf_block else next(iter(gltf_block.keys())))
    entry = gltf_block[chosen_res]["gltf"]
    model_dir = MOD_CACHE / asset_id
    model_dir.mkdir(parents=True, exist_ok=True)

    main_url = entry["url"]
    main_name = os.path.basename(main_url.split("?")[0])
    main_dest = model_dir / main_name
    download_file(main_url, main_dest)

    includes = entry.get("include", {})
    for rel_path, info in includes.items():
        inc_dest = model_dir / rel_path
        download_file(info["url"], inc_dest)

    return str(main_dest)


# =============================================================================
# PROCEDURAL HIGH-RES TEXTURE GENERATORS (PIL)
# =============================================================================
def generate_foundry_sign_textures() -> tuple:
    """Create weathered Harare painted steel sign: BHEKI'S FOUNDRY — MSASA."""
    diff_path = GEN_TEX_DIR / "bhekis_foundry_sign_diff.png"
    rough_path = GEN_TEX_DIR / "bhekis_foundry_sign_rough.png"

    W, H = 2048, 480
    rng = random.Random(77)

    # Base faded dark slate-navy industrial enamel
    img = Image.new("RGB", (W, H), (30, 42, 54))
    draw = ImageDraw.Draw(img)

    # Subtle weathered metal mottling & sun fade
    for _ in range(1800):
        x = rng.randint(0, W - 1)
        y = rng.randint(0, H - 1)
        r = rng.randint(8, 55)
        c = rng.randint(-12, 16)
        col = (max(10, min(255, 32 + c)), max(10, min(255, 44 + c)), max(10, min(255, 56 + c)))
        draw.ellipse((x - r, y - r, x + r, y + r), fill=col)

    img = img.filter(ImageFilter.GaussianBlur(radius=6))
    draw = ImageDraw.Draw(img)

    # Double industrial yellow border frame
    draw.rectangle((18, 18, W - 18, H - 18), outline=(218, 162, 34), width=10)
    draw.rectangle((36, 36, W - 36, H - 36), outline=(185, 136, 28), width=4)

    # Corner bolts / rivets + rust streaks dripping downward
    bolt_positions = [
        (66, 66), (W // 2, 62), (W - 66, 66),
        (66, H - 66), (W // 2, H - 62), (W - 66, H - 66),
    ]
    for bx, by in bolt_positions:
        # Rust streak downward
        streak_len = rng.randint(55, 135)
        for s in range(streak_len):
            alpha = 1.0 - (s / streak_len)
            w_s = max(2, int(11 * alpha))
            rc = (
                int(32 + (115 - 32) * alpha * 0.75),
                int(44 + (54 - 44) * alpha * 0.75),
                int(56 + (26 - 56) * alpha * 0.75),
            )
            draw.ellipse((bx - w_s, by + s, bx + w_s, by + s + 4), fill=rc)
        draw.ellipse((bx - 12, by - 12, bx + 12, by + 12), fill=(82, 54, 34), outline=(45, 32, 22), width=3)

    # Load crisp bold system font
    font_paths = [
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
        "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf",
        "/usr/share/fonts/truetype/freefont/FreeSansBold.ttf",
    ]
    font_file = next((p for p in font_paths if os.path.exists(p)), None)
    if font_file:
        f_main = ImageFont.truetype(font_file, 152)
        f_sub = ImageFont.truetype(font_file, 64)
    else:
        f_main = ImageFont.load_default()
        f_sub = ImageFont.load_default()

    title = "BHEKI'S FOUNDRY"
    subtitle = "MSASA  •  STEEL FABRICATION & CASTING"

    tb = draw.textbbox((0, 0), title, font=f_main)
    tw, th = tb[2] - tb[0], tb[3] - tb[1]
    tx = (W - tw) // 2
    ty = 96
    # Painted drop shadow
    draw.text((tx + 6, ty + 6), title, font=f_main, fill=(14, 18, 22))
    draw.text((tx, ty), title, font=f_main, fill=(238, 180, 42))

    # Divider line
    draw.rectangle((220, 292, W - 220, 298), fill=(210, 155, 38))

    sb = draw.textbbox((0, 0), subtitle, font=f_sub)
    sw = sb[2] - sb[0]
    sx = (W - sw) // 2
    sy = 322
    draw.text((sx + 4, sy + 4), subtitle, font=f_sub, fill=(14, 18, 22))
    draw.text((sx, sy), subtitle, font=f_sub, fill=(226, 224, 214))

    # Edge rust chipping & vertical rainwater grime streaks
    for _ in range(95):
        ex = rng.choice([rng.randint(0, 65), rng.randint(W - 65, W), rng.randint(0, W)])
        ey = rng.choice([rng.randint(0, 50), rng.randint(H - 55, H)]) if 65 < ex < W - 65 else rng.randint(0, H)
        rw = rng.randint(10, 44)
        rh = rng.randint(6, 28)
        draw.ellipse((ex - rw, ey - rh, ex + rw, ey + rh), fill=(rng.randint(92, 128), rng.randint(46, 66), rng.randint(24, 36)))

    for _ in range(280):
        sx = rng.randint(40, W - 40)
        sy = rng.randint(40, H - 40)
        draw.line((sx, sy, sx + rng.randint(-18, 18), sy + rng.randint(-5, 5)), fill=(58, 64, 68), width=rng.randint(1, 2))

    img.save(diff_path)

    # Matching roughness map (matte rust, semi-satin faded enamel)
    rough = Image.new("L", (W, H), 150)
    rdraw = ImageDraw.Draw(rough)
    for _ in range(600):
        x = rng.randint(0, W - 1)
        y = rng.randint(0, H - 1)
        r = rng.randint(10, 48)
        rdraw.ellipse((x - r, y - r, x + r, y + r), fill=rng.randint(120, 225))
    rough = rough.filter(ImageFilter.GaussianBlur(radius=4))
    rough.save(rough_path)

    return str(diff_path), str(rough_path)


def generate_hazard_stripe_texture() -> str:
    """Generate weathered safety-yellow and charcoal-black diagonal hazard stripe texture."""
    out_path = GEN_TEX_DIR / "hazard_yellow_black.png"
    W, H = 1024, 512
    rng = random.Random(101)
    img = Image.new("RGB", (W, H), (222, 166, 22))
    draw = ImageDraw.Draw(img)

    stripe_w = 96
    for offset in range(-H, W + H, stripe_w * 2):
        poly = [
            (offset, H),
            (offset + stripe_w, H),
            (offset + stripe_w + H, 0),
            (offset + H, 0),
        ]
        draw.polygon(poly, fill=(24, 24, 26))

    # Industrial grease, scuffs & edge chips
    for _ in range(900):
        x = rng.randint(0, W - 1)
        y = rng.randint(0, H - 1)
        r = rng.randint(3, 22)
        c = rng.randint(35, 95)
        draw.ellipse((x - r, y - r, x + r, y + r), fill=(c, c - 4, c - 8))

    img = img.filter(ImageFilter.GaussianBlur(radius=1.2))
    img.save(out_path)
    return str(out_path)


def generate_oil_stain_texture() -> str:
    """Generate soft dark oil-stain decal texture with alpha for the concrete apron."""
    out_path = GEN_TEX_DIR / "oil_stain_decal.png"
    S = 512
    rng = random.Random(202)
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    cx, cy = S // 2, S // 2
    for _ in range(65):
        ox = cx + rng.randint(-120, 120)
        oy = cy + rng.randint(-120, 120)
        rx = rng.randint(25, 115)
        ry = rng.randint(20, 95)
        dist = math.hypot(ox - cx, oy - cy) / 180.0
        alpha = int(max(12, min(145, 120 * (1.0 - dist * 0.65))))
        draw.ellipse((ox - rx, oy - ry, ox + rx, oy + ry), fill=(18, 16, 14, alpha))

    img = img.filter(ImageFilter.GaussianBlur(radius=18))
    img.save(out_path)
    return str(out_path)


# =============================================================================
# BLENDER SCENE HELPERS & PBR MATERIAL BUILDERS
# =============================================================================
def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def get_or_create_collection(name: str, parent=None):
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


def load_image_cached(filepath: str, colorspace: str = "sRGB"):
    key = os.path.abspath(filepath)
    for img in bpy.data.images:
        if os.path.abspath(bpy.path.abspath(img.filepath)) == key:
            return img
    img = bpy.data.images.load(filepath)
    img.colorspace_settings.name = colorspace
    return img


def make_pbr_material(
    name: str,
    tex_maps: dict,
    uv_scale=(1.0, 1.0),
    metallic=0.0,
    roughness_mult=1.0,
    normal_strength=1.0,
    tint=(1.0, 1.0, 1.0),
    tint_fac=0.0,
    use_box_mapping=False,
    box_scale=0.5,
):
    if name in bpy.data.materials:
        return bpy.data.materials[name]

    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (600, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (260, 0)
    bsdf.inputs["Metallic"].default_value = metallic
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tex_coord = nt.nodes.new("ShaderNodeTexCoord")
    tex_coord.location = (-900, 0)
    mapping = nt.nodes.new("ShaderNodeMapping")
    mapping.location = (-680, 0)
    if use_box_mapping:
        mapping.inputs["Scale"].default_value = (box_scale, box_scale, box_scale)
        nt.links.new(tex_coord.outputs["Object"], mapping.inputs["Vector"])
    else:
        mapping.inputs["Scale"].default_value = (uv_scale[0], uv_scale[1], 1.0)
        nt.links.new(tex_coord.outputs["UV"], mapping.inputs["Vector"])

    # Diffuse
    if "diff" in tex_maps:
        t_diff = nt.nodes.new("ShaderNodeTexImage")
        t_diff.location = (-380, 260)
        t_diff.image = load_image_cached(tex_maps["diff"], "sRGB")
        if use_box_mapping:
            t_diff.projection = "BOX"
            t_diff.projection_blend = 0.2
        nt.links.new(mapping.outputs["Vector"], t_diff.inputs["Vector"])

        if tint_fac > 0.0:
            mix = nt.nodes.new("ShaderNodeMix")
            mix.data_type = "RGBA"
            mix.blend_type = "MIX" if (tint and max(tint) > 0.65 and name in ("Mat_IBR_GalvCladding", "Mat_CorrugatedRoof")) else "MULTIPLY"
            mix.location = (-40, 260)
            mix.inputs["Factor"].default_value = tint_fac
            mix.inputs[7].default_value = (tint[0], tint[1], tint[2], 1.0)
            nt.links.new(t_diff.outputs["Color"], mix.inputs[6])
            nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
        else:
            nt.links.new(t_diff.outputs["Color"], bsdf.inputs["Base Color"])
    else:
        bsdf.inputs["Base Color"].default_value = (tint[0], tint[1], tint[2], 1.0)

    # Roughness
    if "rough" in tex_maps:
        t_rough = nt.nodes.new("ShaderNodeTexImage")
        t_rough.location = (-380, -20)
        t_rough.image = load_image_cached(tex_maps["rough"], "Non-Color")
        if use_box_mapping:
            t_rough.projection = "BOX"
            t_rough.projection_blend = 0.2
        nt.links.new(mapping.outputs["Vector"], t_rough.inputs["Vector"])
        if abs(roughness_mult - 1.0) > 0.01:
            math_n = nt.nodes.new("ShaderNodeMath")
            math_n.operation = "MULTIPLY"
            math_n.use_clamp = True
            math_n.location = (-40, -20)
            math_n.inputs[1].default_value = roughness_mult
            nt.links.new(t_rough.outputs["Color"], math_n.inputs[0])
            nt.links.new(math_n.outputs["Value"], bsdf.inputs["Roughness"])
        else:
            nt.links.new(t_rough.outputs["Color"], bsdf.inputs["Roughness"])
    else:
        bsdf.inputs["Roughness"].default_value = 0.6

    # Normal
    if "nor_gl" in tex_maps:
        t_nor = nt.nodes.new("ShaderNodeTexImage")
        t_nor.location = (-380, -320)
        t_nor.image = load_image_cached(tex_maps["nor_gl"], "Non-Color")
        if use_box_mapping:
            t_nor.projection = "BOX"
            t_nor.projection_blend = 0.2
        nt.links.new(mapping.outputs["Vector"], t_nor.inputs["Vector"])
        nmap = nt.nodes.new("ShaderNodeNormalMap")
        nmap.location = (-40, -320)
        nmap.inputs["Strength"].default_value = normal_strength
        nt.links.new(t_nor.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

    return mat


def make_simple_material(name: str, color=(0.5, 0.5, 0.5), metallic=0.0, roughness=0.5, emission=None, emission_strength=0.0):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission is not None and emission_strength > 0.0:
        bsdf.inputs["Emission"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
        if hasattr(mat, "cycles") and hasattr(mat.cycles, "emission_sampling"):
            mat.cycles.emission_sampling = "NONE"
    return mat


def make_image_material(name: str, diff_path: str, rough_path: str = None, metallic=0.15, roughness=0.45, uv_scale=(1.0, 1.0), alpha_blend=False):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (500, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (180, 0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tc = nt.nodes.new("ShaderNodeTexCoord")
    tc.location = (-680, 0)
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.location = (-480, 0)
    mp.inputs["Scale"].default_value = (uv_scale[0], uv_scale[1], 1.0)
    nt.links.new(tc.outputs["UV"], mp.inputs["Vector"])

    ti = nt.nodes.new("ShaderNodeTexImage")
    ti.location = (-200, 160)
    ti.image = load_image_cached(diff_path, "sRGB")
    nt.links.new(mp.outputs["Vector"], ti.inputs["Vector"])
    nt.links.new(ti.outputs["Color"], bsdf.inputs["Base Color"])
    if alpha_blend:
        nt.links.new(ti.outputs["Alpha"], bsdf.inputs["Alpha"])
        mat.blend_method = "BLEND"

    if rough_path:
        tr = nt.nodes.new("ShaderNodeTexImage")
        tr.location = (-200, -140)
        tr.image = load_image_cached(rough_path, "Non-Color")
        nt.links.new(mp.outputs["Vector"], tr.inputs["Vector"])
        nt.links.new(tr.outputs["Color"], bsdf.inputs["Roughness"])
    return mat


def apply_box_uv(obj, scale=1.0):
    """Assign clean world-scale cubic UV coordinates to a mesh using bmesh."""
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
            elif ax >= ay and ax >= az:
                u, v = co.y * scale, co.z * scale
            else:
                u, v = co.x * scale, co.z * scale
            loop[uv_layer].uv = (u, v)
    bm.to_mesh(mesh)
    bm.free()


def create_box(name, size, loc, mat, col, rot=(0, 0, 0), bevel_width=0.0, uv_scale=0.5):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    if bevel_width > 0.0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel_width, segments=2, affect="EDGES")
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(loc)
    obj.rotation_euler = Euler(rot)
    if mat:
        obj.data.materials.append(mat)
    apply_box_uv(obj, scale=uv_scale)
    link_obj(obj, col)
    return obj


def create_cylinder(name, radius, depth, loc, mat, col, segments=24, rot=(0, 0, 0), bevel=0.0, uv_scale=1.0):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segments, radius1=radius, radius2=radius, depth=depth)
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=2, affect="EDGES")
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(loc)
    obj.rotation_euler = Euler(rot)
    if mat:
        obj.data.materials.append(mat)
    apply_box_uv(obj, scale=uv_scale)
    for p in obj.data.polygons:
        p.use_smooth = True
    link_obj(obj, col)
    return obj


def create_ibeam(name, length, width, height, flange_t, web_t, loc, rot, mat, col):
    """Build a genuine steel I-beam cross-section extruded along local X."""
    bm = bmesh.new()
    hw = width * 0.5
    hh = height * 0.5
    hwt = web_t * 0.5
    hl = length * 0.5

    # 12-point I-beam profile in YZ plane
    pts = [
        (-hw, -hh), (hw, -hh), (hw, -hh + flange_t),
        (hwt, -hh + flange_t), (hwt, hh - flange_t), (hw, hh - flange_t),
        (hw, hh), (-hw, hh), (-hw, hh - flange_t),
        (-hwt, hh - flange_t), (-hwt, -hh + flange_t), (-hw, -hh + flange_t),
    ]
    v_front = [bm.verts.new((-hl, y, z)) for (y, z) in pts]
    v_back = [bm.verts.new((hl, y, z)) for (y, z) in pts]

    n = len(pts)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((v_front[i], v_front[j], v_back[j], v_back[i]))
    bm.faces.new(list(reversed(v_front)))
    bm.faces.new(v_back)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)

    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(loc)
    obj.rotation_euler = Euler(rot)
    if mat:
        obj.data.materials.append(mat)
    apply_box_uv(obj, scale=0.6)
    link_obj(obj, col)
    return obj


def create_corrugated_panel(
    name,
    width,
    height,
    loc,
    rot,
    mat,
    col,
    pitch=0.18,
    rib_depth=0.032,
    thickness=0.012,
    taper_top_z0=None,
    taper_top_z1=None,
):
    """
    Create a true 3D corrugated IBR trapezoidal/wave metal cladding panel in local XZ plane
    (width along X from -width/2..+width/2, height along Z from 0..height, ribs protruding along Y).
    Supports sloped top edge (for gable walls) via taper_top_z0 / taper_top_z1.
    """
    bm = bmesh.new()
    num_waves = max(2, int(round(width / pitch)))
    steps_per_wave = 4  # trapezoidal IBR profile: valley, up, crest, down
    total_steps = num_waves * steps_per_wave

    profile_pattern = [0.0, 0.0, 1.0, 1.0]  # flat valley, rising flank, flat crest, falling flank
    xs = []
    ys = []
    for i in range(total_steps + 1):
        t = i / total_steps
        x = -width * 0.5 + t * width
        # IBR trapezoidal offset within each rib
        phase = i % steps_per_wave
        y = rib_depth * profile_pattern[phase]
        xs.append(x)
        ys.append(y)

    # Create front and back faces for real 3D thickness
    top_f, bot_f, top_b, bot_b = [], [], [], []
    for i in range(len(xs)):
        t = i / total_steps
        z_top = height if (taper_top_z0 is None or taper_top_z1 is None) else (taper_top_z0 * (1.0 - t) + taper_top_z1 * t)
        z_top = max(0.05, z_top)
        bot_f.append(bm.verts.new((xs[i], ys[i], 0.0)))
        top_f.append(bm.verts.new((xs[i], ys[i], z_top)))
        bot_b.append(bm.verts.new((xs[i], ys[i] + thickness, 0.0)))
        top_b.append(bm.verts.new((xs[i], ys[i] + thickness, z_top)))

    for i in range(len(xs) - 1):
        bm.faces.new((bot_f[i], bot_f[i + 1], top_f[i + 1], top_f[i]))
        bm.faces.new((bot_b[i + 1], bot_b[i], top_b[i], top_b[i + 1]))
        bm.faces.new((top_f[i], top_f[i + 1], top_b[i + 1], top_b[i]))
        bm.faces.new((bot_b[i], bot_b[i + 1], bot_f[i + 1], bot_f[i]))

    # Side caps
    bm.faces.new((bot_b[0], bot_f[0], top_f[0], top_b[0]))
    bm.faces.new((bot_f[-1], bot_b[-1], top_b[-1], top_f[-1]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(loc)
    obj.rotation_euler = Euler(rot)
    if mat:
        obj.data.materials.append(mat)
    apply_box_uv(obj, scale=0.45)
    link_obj(obj, col)
    return obj


# =============================================================================
# GLTF MODEL IMPORTER WITH TRUE DATA-BLOCK INSTANCING & GROUNDING
# =============================================================================
_GLTF_TEMPLATE_CACHE = {}


def _tint_materials_once(objs, tint_color, tint_strength):
    seen_mats = set()
    for o in objs:
        if o.type != "MESH":
            continue
        for slot in o.material_slots:
            m = slot.material
            if m and m.use_nodes and m.name not in seen_mats:
                seen_mats.add(m.name)
                nt = m.node_tree
                bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
                if bsdf and bsdf.inputs["Base Color"].is_linked:
                    link = bsdf.inputs["Base Color"].links[0]
                    from_sock = link.from_socket
                    nt.links.remove(link)
                    mix = nt.nodes.new("ShaderNodeMix")
                    mix.data_type = "RGBA"
                    mix.blend_type = "MIX"
                    mix.inputs["Factor"].default_value = tint_strength
                    mix.inputs[7].default_value = (*tint_color, 1.0)
                    nt.links.new(from_sock, mix.inputs[6])
                    nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])


def import_gltf_asset(gltf_path: str, name_prefix: str, target_col, loc=(0, 0, 0), rot_z=0.0, scale=1.0, ground_z=0.0, tint_color=None, tint_strength=0.0, name_filter=None):
    """
    Import a Poly Haven glTF model ONCE into _GLTF_TEMPLATE_CACHE, then create lightweight
    instanced copies sharing mesh & material data-blocks (massive RAM & BVH savings),
    and snap world min-Z strictly to ground_z.
    """
    cache_key = gltf_path
    if cache_key not in _GLTF_TEMPLATE_CACHE:
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=gltf_path)
        after = set(bpy.data.objects)
        imported = list(after - before)
        if not imported:
            return None
        if tint_color is not None and tint_strength > 0.0:
            _tint_materials_once(imported, tint_color, tint_strength)
        # Unlink template objects from scene collections so only placed instances are rendered/exported
        for o in imported:
            for c in list(o.users_collection):
                c.objects.unlink(o)
        _GLTF_TEMPLATE_CACHE[cache_key] = imported

    templates = _GLTF_TEMPLATE_CACHE[cache_key]
    if name_filter is not None:
        selected = [t for t in templates if any(nf in t.name for nf in name_filter)]
        if selected:
            templates = selected
    root = bpy.data.objects.new(name_prefix, None)
    root.empty_display_size = 0.25
    link_obj(root, target_col)

    clone_map = {}
    for t in templates:
        c = t.copy()  # shares t.data (mesh) and materials!
        c.name = f"{name_prefix}_{t.name}"
        if name_filter is not None:
            c.location = Vector((0, 0, 0))
        link_obj(c, target_col)
        clone_map[t] = c

    for t, c in clone_map.items():
        if t.parent in clone_map:
            c.parent = clone_map[t.parent]
        else:
            c.parent = root

    root.scale = (scale, scale, scale)
    root.rotation_euler = (0.0, 0.0, rot_z)
    root.location = Vector(loc)
    bpy.context.view_layer.update()

    min_z = float("inf")
    for c in clone_map.values():
        if c.type == "MESH":
            for corner in c.bound_box:
                wc = c.matrix_world @ Vector(corner)
                if wc.z < min_z:
                    min_z = wc.z

    if min_z < float("inf"):
        root.location.z += (ground_z - min_z)
        bpy.context.view_layer.update()

    return root


# =============================================================================
# ARCHITECTURAL COMPONENT BUILDERS
# =============================================================================
def create_roof_slope_panel(name, y0, y1, x_eave, z_eave, x_ridge, z_ridge, mat, col, pitch=0.19, rib_depth=0.032):
    """Build a real 3D corrugated roof slope panel running from (x_eave, z_eave) to (x_ridge, z_ridge) over Y in [y0, y1]."""
    bm = bmesh.new()
    width_y = y1 - y0
    n_ribs = max(4, int(round(width_y / pitch)))
    steps_per_rib = 4
    total_y = n_ribs * steps_per_rib
    dx = x_ridge - x_eave
    dz = z_ridge - z_eave
    slope_len = math.hypot(dx, dz)
    # Outward normal (pointing up-and-out from roof slope)
    nx = -dz / slope_len
    nz = dx / slope_len
    if nz < 0:
        nx, nz = -nx, -nz

    verts_eave = []
    verts_ridge = []
    for i in range(total_y + 1):
        u = i / total_y
        y = y0 + u * width_y
        phase = (i % steps_per_rib) / steps_per_rib
        if phase < 0.25:
            off = -rib_depth * 0.5
        elif phase < 0.5:
            off = -rib_depth * 0.5 + rib_depth * ((phase - 0.25) / 0.25)
        elif phase < 0.75:
            off = rib_depth * 0.5
        else:
            off = rib_depth * 0.5 - rib_depth * ((phase - 0.75) / 0.25)
        ve = bm.verts.new((x_eave + nx * off, y, z_eave + nz * off))
        vr = bm.verts.new((x_ridge + nx * off, y, z_ridge + nz * off))
        verts_eave.append(ve)
        verts_ridge.append(vr)

    bm.verts.ensure_lookup_table()
    uv_layer = bm.loops.layers.uv.verify()
    for i in range(total_y):
        f = bm.faces.new((verts_eave[i], verts_eave[i + 1], verts_ridge[i + 1], verts_ridge[i]))
        u0 = (i / total_y) * width_y * 0.5
        u1 = ((i + 1) / total_y) * width_y * 0.5
        v1 = slope_len * 0.5
        f.loops[0][uv_layer].uv = (u0, 0.0)
        f.loops[1][uv_layer].uv = (u1, 0.0)
        f.loops[2][uv_layer].uv = (u1, v1)
        f.loops[3][uv_layer].uv = (u0, v1)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(mat)
    mod = obj.modifiers.new("Solidify", type="SOLIDIFY")
    mod.thickness = 0.014
    mod.offset = 0.0
    link_obj(obj, col)
    return obj


def build_clerestory_window(name, width, height, loc, rot_z, mats, col):
    """
    Build a Harare industrial steel-framed clerestory factory window with:
    - Weathered precast concrete sill
    - Dark steel perimeter frame & 4x2 mullions
    - Welded vertical & horizontal steel burglar bars
    - Semi-reflective dusty industrial glass panes
    """
    root = bpy.data.objects.new(name, None)
    root.location = Vector(loc)
    root.rotation_euler = Euler((0, 0, rot_z))
    link_obj(root, col)

    def add_child(obj):
        obj.parent = root
        return obj

    # Precast concrete sill
    add_child(create_box(f"{name}_sill", (width + 0.16, 0.34, 0.09), (0, -0.04, -0.045), mats["concrete_wall"], col, bevel_width=0.008))
    # Concrete lintel above
    add_child(create_box(f"{name}_lintel", (width + 0.14, 0.30, 0.11), (0, -0.02, height + 0.055), mats["concrete_wall"], col, bevel_width=0.006))

    frame_t = 0.055
    frame_d = 0.12
    # Outer steel frame
    add_child(create_box(f"{name}_f_bot", (width, frame_d, frame_t), (0, 0, frame_t * 0.5), mats["steel_dark"], col))
    add_child(create_box(f"{name}_f_top", (width, frame_d, frame_t), (0, 0, height - frame_t * 0.5), mats["steel_dark"], col))
    add_child(create_box(f"{name}_f_l", (frame_t, frame_d, height), (-width * 0.5 + frame_t * 0.5, 0, height * 0.5), mats["steel_dark"], col))
    add_child(create_box(f"{name}_f_r", (frame_t, frame_d, height), (width * 0.5 - frame_t * 0.5, 0, height * 0.5), mats["steel_dark"], col))

    # Mullions (vertical & horizontal)
    cols = max(3, int(round(width / 0.55)))
    for i in range(1, cols):
        mx = -width * 0.5 + i * (width / cols)
        add_child(create_box(f"{name}_mv_{i}", (0.032, 0.07, height - frame_t * 2), (mx, 0, height * 0.5), mats["steel_dark"], col))
    add_child(create_box(f"{name}_mh_1", (width - frame_t * 2, 0.07, 0.032), (0, 0, height * 0.5), mats["steel_dark"], col))

    # Welded steel burglar bars (slightly recessed in front of glass)
    bar_spacing = 0.14
    num_bars = int((width - 0.16) / bar_spacing)
    for i in range(num_bars + 1):
        bx = -width * 0.5 + 0.08 + i * ((width - 0.16) / max(1, num_bars))
        add_child(create_cylinder(f"{name}_bbar_v_{i}", 0.009, height - 0.08, (bx, -0.05, height * 0.5), mats["steel_dark"], col, segments=8))
    for hz in (height * 0.25, height * 0.50, height * 0.75):
        add_child(create_box(f"{name}_bbar_h_{hz:.2f}", (width - 0.06, 0.025, 0.012), (0, -0.05, hz), mats["steel_dark"], col))

    # Dusty industrial glass pane
    add_child(create_box(f"{name}_glass", (width - 0.08, 0.012, height - 0.08), (0, 0.015, height * 0.5), mats["glass"], col))
    return root


def build_shutter_bay(name, width, height, x_center, y_wall, mats, col):
    """Build wide-open rolled-up corrugated galvanized shutter door assembly."""
    root = bpy.data.objects.new(name, None)
    root.location = Vector((x_center, y_wall, 0.0))
    link_obj(root, col)

    def add_c(obj):
        obj.parent = root
        return obj

    # Steel side guide U-channels
    for side in (-1, 1):
        gx = side * (width * 0.5 + 0.05)
        add_c(create_box(f"{name}_guide_{side}", (0.10, 0.16, height + 0.10), (gx, -0.06, (height + 0.10) * 0.5), mats["galv_steel"], col, bevel_width=0.005))
        # Steel lintel bracket plates
        add_c(create_box(f"{name}_brkt_{side}", (0.04, 0.42, 0.46), (gx, -0.18, height + 0.28), mats["steel_dark"], col))

    # Rolled-up shutter drum housing & visible corrugated drum roll
    add_c(create_cylinder(
        f"{name}_roll_drum",
        0.22,
        width + 0.16,
        (0, -0.16, height + 0.28),
        mats["shutter"],
        col,
        segments=24,
        rot=(0, math.pi * 0.5, 0),
        uv_scale=0.8,
    ))
    # Protective galvanized hood valance over the top of the drum
    add_c(create_box(f"{name}_hood_top", (width + 0.28, 0.48, 0.04), (0, -0.18, height + 0.52), mats["galv_steel"], col, bevel_width=0.005))
    add_c(create_box(f"{name}_hood_front", (width + 0.28, 0.03, 0.24), (0, -0.41, height + 0.41), mats["galv_steel"], col))

    # Slightly visible bottom edge of rolled-up corrugated slats hanging 0.24m below lintel
    for s in range(3):
        sz = height - 0.04 - s * 0.075
        add_c(create_box(f"{name}_slat_{s}", (width + 0.02, 0.035, 0.068), (0, -0.06, sz), mats["shutter"], col, bevel_width=0.004))

    # Bottom heavy T-bar & pull handles
    add_c(create_box(f"{name}_tbar", (width + 0.04, 0.07, 0.055), (0, -0.06, height - 0.26), mats["steel_dark"], col))
    for hx in (-width * 0.28, width * 0.28):
        add_c(create_box(f"{name}_handle_{hx:.1f}", (0.18, 0.04, 0.025), (hx, -0.10, height - 0.30), mats["steel_dark"], col))

    # Hanging manual hoist chain on right jamb
    chain_x = width * 0.5 + 0.15
    for k in range(28):
        cz = height - 0.10 - k * 0.10
        if cz < 1.15:
            break
        add_c(create_box(f"{name}_chain_{k}", (0.022, 0.016, 0.055), (chain_x, -0.10, cz), mats["galv_steel"], col, rot=(0, 0, (k % 2) * math.pi * 0.5)))

    # Threshold concrete ramp lip
    add_c(create_box(f"{name}_ramp", (width + 0.10, 0.36, 0.045), (0, -0.14, 0.02), mats["concrete_wall"], col, bevel_width=0.008))
    return root


def build_bridge_crane(y_pos, z_rail, span_x, mats, col):
    """Build overhead yellow-and-black hazard-striped steel bridge crane on runway rails."""
    # Runway rails along both side walls
    for side, x_wall in [("L", -span_x * 0.5), ("R", span_x * 0.5)]:
        create_ibeam(f"CraneRail_{side}", 11.4, 0.20, 0.30, 0.028, 0.018, (x_wall, 6.0, z_rail), (0, 0, math.pi * 0.5), mats["steel_dark"], col)
        # Corbel brackets mounting rails to columns
        for cy in (0.35, 4.0, 8.0, 11.65):
            bx = x_wall - 0.16 if side == "L" else x_wall + 0.16
            create_box(f"CraneCorbel_{side}_{cy:.1f}", (0.34, 0.24, 0.36), (bx, cy, z_rail - 0.22), mats["steel_dark"], col, bevel_width=0.008)

    # Double-girder hazard-striped crane bridge spanning across hall
    bridge_z = z_rail + 0.36
    for dy, tag in [(-0.34, "Front"), (0.34, "Rear")]:
        girder = create_box(
            f"CraneGirder_{tag}",
            (span_x - 0.10, 0.22, 0.52),
            (0.0, y_pos + dy, bridge_z),
            mats["hazard"],
            col,
            bevel_width=0.012,
            uv_scale=0.55,
        )
        # Top and bottom dark steel flange caps
        create_box(f"CraneFlangeTop_{tag}", (span_x - 0.08, 0.28, 0.035), (0.0, y_pos + dy, bridge_z + 0.275), mats["steel_dark"], col)
        create_box(f"CraneFlangeBot_{tag}", (span_x - 0.08, 0.28, 0.035), (0.0, y_pos + dy, bridge_z - 0.275), mats["steel_dark"], col)

    # End trucks riding on the rails
    for side, x_pos in [("L", -span_x * 0.5), ("R", span_x * 0.5)]:
        create_box(f"CraneEndTruck_{side}", (0.32, 1.35, 0.30), (x_pos, y_pos, z_rail + 0.24), mats["hazard"], col, bevel_width=0.01)
        for wy in (-0.48, 0.48):
            create_cylinder(f"CraneWheel_{side}_{wy:.1f}", 0.11, 0.12, (x_pos, y_pos + wy, z_rail + 0.18), mats["steel_dark"], col, rot=(0, math.pi * 0.5, 0))

    # Hoist trolley & electric motor drum
    trolley_x = -2.35
    create_box("CraneTrolley_Frame", (0.88, 0.96, 0.26), (trolley_x, y_pos, bridge_z + 0.32), mats["steel_dark"], col, bevel_width=0.01)
    create_cylinder("CraneHoist_Drum", 0.20, 0.56, (trolley_x, y_pos, bridge_z - 0.02), mats["steel_rust"], col, rot=(0, math.pi * 0.5, 0))
    create_cylinder("CraneHoist_Motor", 0.16, 0.38, (trolley_x + 0.44, y_pos, bridge_z - 0.02), mats["blue_drum"], col, rot=(0, math.pi * 0.5, 0))

    # Wire ropes & hanging hazard pulley hook block
    hook_z = 2.65
    cable_h = (bridge_z - 0.05) - (hook_z + 0.18)
    for dx in (-0.07, 0.07):
        create_cylinder(f"CraneCable_{dx:.2f}", 0.012, cable_h, (trolley_x + dx, y_pos, hook_z + 0.18 + cable_h * 0.5), mats["galv_steel"], col, segments=8)
    create_box("CraneHookBlock", (0.24, 0.16, 0.30), (trolley_x, y_pos, hook_z + 0.04), mats["hazard"], col, bevel_width=0.012, uv_scale=1.5)
    # Forged steel hook C-shape
    create_cylinder("CraneHookNeck", 0.028, 0.14, (trolley_x, y_pos, hook_z - 0.16), mats["steel_dark"], col, segments=12)
    create_box("CraneHookBend", (0.14, 0.045, 0.05), (trolley_x + 0.04, y_pos, hook_z - 0.24), mats["steel_dark"], col, bevel_width=0.015)
    create_box("CraneHookTip", (0.045, 0.045, 0.10), (trolley_x + 0.09, y_pos, hook_z - 0.20), mats["steel_dark"], col, bevel_width=0.012)


def build_forge_hearth(loc, mats, col):
    """Build glowing brick foundry forge & crucible hearth with riveted steel exhaust hood & flue."""
    fx, fy, fz = loc
    # Refractory brick masonry hearth piers & backwall
    create_box("Forge_Pier_L", (0.48, 1.38, 0.90), (fx - 0.66, fy, fz + 0.45), mats["brick"], col, bevel_width=0.01, uv_scale=0.6)
    create_box("Forge_Pier_R", (0.48, 1.38, 0.90), (fx + 0.66, fy, fz + 0.45), mats["brick"], col, bevel_width=0.01, uv_scale=0.6)
    create_box("Forge_BackWall", (1.80, 0.36, 1.32), (fx, fy + 0.51, fz + 0.66), mats["brick"], col, bevel_width=0.01, uv_scale=0.6)
    # Thick cast-iron / steel hearth slab
    create_box("Forge_Slab", (1.88, 1.46, 0.10), (fx, fy, fz + 0.95), mats["steel_dark"], col, bevel_width=0.012)
    # Side firebrick cheeks
    create_box("Forge_Cheek_L", (0.24, 1.05, 0.36), (fx - 0.78, fy + 0.08, fz + 1.18), mats["brick"], col, bevel_width=0.008)
    create_box("Forge_Cheek_R", (0.24, 1.05, 0.36), (fx + 0.78, fy + 0.08, fz + 1.18), mats["brick"], col, bevel_width=0.008)

    # Glowing coal/coke bed (irregular faceted lumps with blackbody amber/orange emission)
    rng = random.Random(303)
    for i in range(26):
        cx = fx + rng.uniform(-0.46, 0.46)
        cy = fy + rng.uniform(-0.34, 0.24)
        cz = fz + 1.02 + rng.uniform(0.0, 0.09)
        r = rng.uniform(0.06, 0.13)
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=1, radius=r)
        for v in bm.verts:
            v.co.z *= 0.65
            v.co.x *= rng.uniform(0.8, 1.25)
        mesh = bpy.data.meshes.new(f"ForgeCoal_{i}")
        bm.to_mesh(mesh)
        bm.free()
        cobj = bpy.data.objects.new(f"ForgeCoal_{i}", mesh)
        cobj.location = (cx, cy, cz)
        cobj.data.materials.append(mats["glow_ember"] if i % 4 != 0 else mats["steel_dark"])
        link_obj(cobj, col)

    # Glowing white-hot foundry crucible sitting in the embers
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=24, radius1=0.17, radius2=0.22, depth=0.36)
    mesh = bpy.data.meshes.new("Forge_Crucible")
    bm.to_mesh(mesh)
    bm.free()
    cruc = bpy.data.objects.new("Forge_Crucible", mesh)
    cruc.location = (fx, fy - 0.02, fz + 1.20)
    cruc.data.materials.append(mats["crucible_hot"])
    for p in cruc.data.polygons:
        p.use_smooth = True
    link_obj(cruc, col)

    # Molten metal pool glowing inside the crucible rim
    create_cylinder("Forge_MoltenPool", 0.18, 0.04, (fx, fy - 0.02, fz + 1.37), mats["glow_molten"], col, segments=20)

    # Heavy tapered riveted steel exhaust hood above hearth
    bm = bmesh.new()
    b0 = [
        bm.verts.new((-0.98, -0.78, 0.0)),
        bm.verts.new((0.98, -0.78, 0.0)),
        bm.verts.new((0.98, 0.72, 0.0)),
        bm.verts.new((-0.98, 0.72, 0.0)),
    ]
    b1 = [
        bm.verts.new((-0.34, -0.34, 1.18)),
        bm.verts.new((0.34, -0.34, 1.18)),
        bm.verts.new((0.34, 0.34, 1.18)),
        bm.verts.new((-0.34, 0.34, 1.18)),
    ]
    for i in range(4):
        j = (i + 1) % 4
        bm.faces.new((b0[i], b0[j], b1[j], b1[i]))
    bm.faces.new(b1)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("Forge_Hood")
    bm.to_mesh(mesh)
    bm.free()
    hood = bpy.data.objects.new("Forge_Hood", mesh)
    hood.location = (fx, fy, fz + 2.02)
    hood.data.materials.append(mats["steel_rust"])
    apply_box_uv(hood, scale=0.6)
    link_obj(hood, col)

    # Hood bottom skirt flange & corner support struts
    create_box("Forge_HoodRim", (2.02, 1.56, 0.08), (fx, fy - 0.03, fz + 2.02), mats["steel_dark"], col)
    for sx in (-0.90, 0.90):
        for sy in (-0.68, 0.64):
            create_cylinder(f"Forge_Strut_{sx:.1f}_{sy:.1f}", 0.024, 1.05, (fx + sx, fy + sy, fz + 1.50), mats["steel_dark"], col, segments=10)

    # Vertical chimney flue pipe rising cleanly through the pitched roof
    create_cylinder("Forge_Flue", 0.25, 4.4, (fx, fy, fz + 5.20), mats["steel_rust"], col, segments=24, uv_scale=0.6)
    create_cylinder("Forge_FlueCollar", 0.31, 0.14, (fx, fy, fz + 3.22), mats["steel_dark"], col, segments=24)


def build_welding_bench(name, loc, rot_z, mats, col):
    """Heavy steel industrial welding & fabrication workbench (grounded cleanly at loc.z)."""
    root = bpy.data.objects.new(name, None)
    root.location = Vector(loc)
    root.rotation_euler = Euler((0, 0, rot_z))
    link_obj(root, col)

    def add_c(o):
        o.parent = root
        return o

    W, D, H = 1.95, 0.92, 0.88
    # Thick steel plate top
    add_c(create_box(f"{name}_top", (W, D, 0.045), (0, 0, H - 0.0225), mats["steel_plate"], col, bevel_width=0.006))
    # Perimeter apron angle-iron
    add_c(create_box(f"{name}_apron_f", (W - 0.08, 0.04, 0.08), (0, -D * 0.5 + 0.05, H - 0.08), mats["steel_dark"], col))
    add_c(create_box(f"{name}_apron_b", (W - 0.08, 0.04, 0.08), (0, D * 0.5 - 0.05, H - 0.08), mats["steel_dark"], col))
    # 4 heavy square-tube legs with floor footpads
    for sx in (-1, 1):
        for sy in (-1, 1):
            lx, ly = sx * (W * 0.5 - 0.08), sy * (D * 0.5 - 0.08)
            add_c(create_box(f"{name}_leg_{sx}_{sy}", (0.065, 0.065, H - 0.05), (lx, ly, (H - 0.05) * 0.5), mats["steel_dark"], col, bevel_width=0.005))
            add_c(create_box(f"{name}_foot_{sx}_{sy}", (0.12, 0.12, 0.018), (lx, ly, 0.009), mats["steel_dark"], col))
    # Lower storage shelf
    add_c(create_box(f"{name}_shelf", (W - 0.16, D - 0.16, 0.028), (0, 0, 0.24), mats["steel_rust"], col))
    # Steel workpieces / angle iron offcuts on top
    add_c(create_ibeam(f"{name}_workpiece", 0.72, 0.12, 0.12, 0.015, 0.012, (0.28, -0.06, H + 0.06), (0, 0, 0.18), mats["steel_rust"], col))
    return root


def build_gas_cylinder_rack(name, loc, rot_z, mats, col):
    """Welded steel rack holding Oxygen (dark green) & Acetylene (maroon) gas cylinders with brass regulators."""
    root = bpy.data.objects.new(name, None)
    root.location = Vector(loc)
    root.rotation_euler = Euler((0, 0, rot_z))
    link_obj(root, col)

    def add_c(o):
        o.parent = root
        return o

    W, D = 1.25, 0.48
    # Welded steel base pallet & rear guard frame
    add_c(create_box(f"{name}_base", (W, D, 0.05), (0, 0, 0.025), mats["steel_dark"], col, bevel_width=0.005))
    for sx in (-1, 1):
        add_c(create_box(f"{name}_post_{sx}", (0.045, 0.045, 1.18), (sx * (W * 0.5 - 0.04), D * 0.5 - 0.04, 0.59), mats["steel_dark"], col))
        add_c(create_box(f"{name}_side_{sx}", (0.04, D, 0.04), (sx * (W * 0.5 - 0.04), 0, 0.85), mats["steel_dark"], col))
    add_c(create_box(f"{name}_rail_back", (W, 0.045, 0.05), (0, D * 0.5 - 0.04, 0.85), mats["steel_dark"], col))
    add_c(create_box(f"{name}_rail_top", (W, 0.045, 0.05), (0, D * 0.5 - 0.04, 1.16), mats["steel_dark"], col))
    # Front safety chain bar
    add_c(create_cylinder(f"{name}_front_bar", 0.014, W - 0.06, (0, -D * 0.5 + 0.04, 0.85), mats["hazard"], col, rot=(0, math.pi * 0.5, 0)))

    # 4 Industrial gas cylinders (2 Oxygen green, 2 Acetylene maroon)
    specs = [
        (-0.42, 1.38, 0.115, mats["cyl_green"]),
        (-0.14, 1.38, 0.115, mats["cyl_green"]),
        (0.15, 1.18, 0.122, mats["cyl_maroon"]),
        (0.43, 1.18, 0.122, mats["cyl_maroon"]),
    ]
    for idx, (cx, ch, cr, cmat) in enumerate(specs):
        body_h = ch - 0.18
        add_c(create_cylinder(f"{name}_cyl_{idx}", cr, body_h, (cx, 0.0, 0.05 + body_h * 0.5), cmat, col, segments=20))
        # Domed shoulder
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=10, radius=cr)
        mesh = bpy.data.meshes.new(f"{name}_dome_{idx}")
        bm.to_mesh(mesh)
        bm.free()
        dome = bpy.data.objects.new(f"{name}_dome_{idx}", mesh)
        dome.location = (cx, 0.0, 0.05 + body_h)
        dome.scale = (1.0, 1.0, 0.85)
        dome.data.materials.append(cmat)
        for p in dome.data.polygons:
            p.use_smooth = True
        link_obj(dome, col)
        add_c(dome)
        # Brass neck valve & regulator gauge
        add_c(create_cylinder(f"{name}_valve_{idx}", 0.024, 0.14, (cx, 0.0, 0.05 + body_h + cr * 0.9), mats["brass"], col, segments=12))
        add_c(create_cylinder(f"{name}_gauge_{idx}", 0.032, 0.025, (cx + 0.04, -0.03, 0.05 + body_h + cr * 1.15), mats["brass"], col, segments=12, rot=(math.pi * 0.5, 0, 0)))

    return root


def build_wooden_pallet(name, loc, rot_z, mats, col):
    """Authentic 1.2m x 1.0m Euro/Harare industrial wooden pallet."""
    root = bpy.data.objects.new(name, None)
    root.location = Vector(loc)
    root.rotation_euler = Euler((0, 0, rot_z))
    link_obj(root, col)

    def add_c(o):
        o.parent = root
        return o

    # 3 longitudinal stringers
    for sy in (-0.42, 0.0, 0.42):
        add_c(create_box(f"{name}_str_{sy:.2f}", (1.20, 0.08, 0.095), (0, sy, 0.068), mats["wood"], col, bevel_width=0.004))
    # 7 top deck boards
    for i in range(7):
        bx = -0.52 + i * (1.04 / 6.0)
        add_c(create_box(f"{name}_top_{i}", (0.125, 1.00, 0.022), (bx, 0, 0.128), mats["wood"], col, bevel_width=0.003))
    # 3 bottom runner boards
    for bx in (-0.52, 0.0, 0.52):
        add_c(create_box(f"{name}_bot_{bx:.2f}", (0.125, 1.00, 0.022), (bx, 0, 0.011), mats["wood"], col, bevel_width=0.003))
    return root


def build_steel_stock_stack(name, loc, rot_z, mats, col):
    """Stacked steel I-beams & strapped rebar bundles resting cleanly on timber dunnage skids."""
    root = bpy.data.objects.new(name, None)
    root.location = Vector(loc)
    root.rotation_euler = Euler((0, 0, rot_z))
    link_obj(root, col)

    def add_c(o):
        o.parent = root
        return o

    # Timber dunnage skids grounded at Z=0
    for dx in (-1.15, 0.0, 1.15):
        add_c(create_box(f"{name}_skid_{dx:.2f}", (0.12, 1.25, 0.09), (dx, 0, 0.045), mats["wood"], col, bevel_width=0.005))

    # Tier 1: 3 heavy steel I-beams
    for idx, dy in enumerate((-0.40, -0.14, 0.12)):
        add_c(create_ibeam(f"{name}_ib1_{idx}", 3.10, 0.18, 0.18, 0.022, 0.015, (0, dy, 0.09 + 0.09), (0, 0, 0), mats["steel_dark"], col))

    # Tier 2: 2 I-beams stacked on timber spacers
    for dx in (-1.0, 1.0):
        add_c(create_box(f"{name}_sp_{dx:.1f}", (0.08, 0.72, 0.04), (dx, -0.14, 0.29), mats["wood"], col))
    for idx, dy in enumerate((-0.28, -0.02)):
        add_c(create_ibeam(f"{name}_ib2_{idx}", 2.85, 0.16, 0.16, 0.02, 0.014, (0.08, dy, 0.31 + 0.08), (0, 0, 0), mats["steel_rust"], col))

    # Rebar bundle resting alongside on the right side of the skids
    for r_idx in range(14):
        row = r_idx // 5
        col_i = r_idx % 5
        ry = 0.36 + col_i * 0.036 + (row % 2) * 0.015
        rz = 0.108 + row * 0.032
        add_c(create_cylinder(f"{name}_rebar_{r_idx}", 0.014, 3.25, (0.05, ry, rz), mats["steel_rust"], col, segments=8, rot=(0, math.pi * 0.5, 0)))

    return root


def build_bollard(name, loc, mats, col):
    """Heavy industrial yellow/black hazard bollard with domed top and bolted baseplate."""
    x, y, z = loc
    create_box(f"{name}_base", (0.28, 0.28, 0.025), (x, y, z + 0.0125), mats["steel_dark"], col, bevel_width=0.004)
    # 4 anchor bolts
    for bx in (-0.10, 0.10):
        for by in (-0.10, 0.10):
            create_cylinder(f"{name}_bolt_{bx:.1f}_{by:.1f}", 0.012, 0.025, (x + bx, y + by, z + 0.03), mats["galv_steel"], col, segments=6)
    # Main post with hazard stripes
    create_cylinder(f"{name}_post", 0.088, 0.88, (x, y, z + 0.025 + 0.44), mats["hazard"], col, segments=20, uv_scale=1.2)
    # Rounded cap
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=18, v_segments=10, radius=0.088)
    mesh = bpy.data.meshes.new(f"{name}_cap")
    bm.to_mesh(mesh)
    bm.free()
    cap = bpy.data.objects.new(f"{name}_cap", mesh)
    cap.location = (x, y, z + 0.905)
    cap.data.materials.append(mats["steel_dark"])
    for p in cap.data.polygons:
        p.use_smooth = True
    link_obj(cap, col)


def build_drainage_grate_channel(x_start, x_end, y_pos, mats, col):
    """Recessed galvanized steel drainage grate channel flush in the concrete apron."""
    length = x_end - x_start
    xc = (x_start + x_end) * 0.5
    # Dark recessed trough bottom slightly below apron
    create_box("Drain_Trough", (length, 0.30, 0.04), (xc, y_pos, -0.025), mats["steel_dark"], col)
    # Galvanized angle-iron curb rails flush at Z=0.006
    for dy in (-0.165, 0.165):
        create_box(f"Drain_Curb_{dy:.2f}", (length, 0.035, 0.016), (xc, y_pos + dy, 0.005), mats["galv_steel"], col)
    # Transverse galvanized steel grate bars
    step = 0.075
    n_bars = int(length / step)
    bm = bmesh.new()
    for i in range(n_bars + 1):
        bx = x_start + i * step
        m = Matrix.Translation((bx, y_pos, 0.004)) @ Matrix.Diagonal((0.024, 0.295, 0.014, 1.0))
        bmesh.ops.create_cube(bm, size=1.0, matrix=m)
    # Longitudinal center spine bar
    m_mid = Matrix.Translation((xc, y_pos, 0.002)) @ Matrix.Diagonal((length, 0.022, 0.012, 1.0))
    bmesh.ops.create_cube(bm, size=1.0, matrix=m_mid)
    mesh = bpy.data.meshes.new("Drain_GrateBars")
    bm.to_mesh(mesh)
    bm.free()
    grate = bpy.data.objects.new("Drain_GrateBars", mesh)
    grate.data.materials.append(mats["galv_steel"])
    apply_box_uv(grate, scale=1.0)
    link_obj(grate, col)


def build_durawall_run(name, start_xy, end_xy, mats, col):
    """Authentic Harare precast concrete panel durawall with slotted posts & angled security wire brackets."""
    p0 = Vector((start_xy[0], start_xy[1], 0.0))
    p1 = Vector((end_xy[0], end_xy[1], 0.0))
    diff = p1 - p0
    total_len = diff.length
    angle = math.atan2(diff.y, diff.x)
    bay_len = 1.85
    n_bays = max(1, int(round(total_len / bay_len)))
    actual_bay = total_len / n_bays

    root = bpy.data.objects.new(name, None)
    root.location = p0
    root.rotation_euler = Euler((0, 0, angle))
    link_obj(root, col)

    def add_c(o):
        o.parent = root
        return o

    wall_h = 2.20
    # Slotted precast concrete posts
    for i in range(n_bays + 1):
        px = i * actual_bay
        add_c(create_box(f"{name}_post_{i}", (0.14, 0.16, wall_h + 0.10), (px, 0, (wall_h + 0.10) * 0.5), mats["concrete_wall"], col, bevel_width=0.008))
        # Angled steel razor-wire extension arm on top
        add_c(create_box(f"{name}_arm_{i}", (0.03, 0.03, 0.45), (px, -0.10, wall_h + 0.26), mats["galv_steel"], col, rot=(0.48, 0, 0)))

    # 4 stacked precast horizontal concrete panels per bay (with realistic seam grooves)
    panel_h = 0.53
    for i in range(n_bays):
        bx = (i + 0.5) * actual_bay
        for row in range(4):
            pz = row * 0.545 + panel_h * 0.5
            add_c(create_box(f"{name}_pan_{i}_{row}", (actual_bay - 0.12, 0.065, panel_h), (bx, 0, pz), mats["concrete_wall"], col, bevel_width=0.005, uv_scale=0.5))

    # 3 horizontal galvanized security wire strands along the top brackets
    for w_idx, (wy, wz) in enumerate([(-0.04, wall_h + 0.16), (-0.12, wall_h + 0.30), (-0.20, wall_h + 0.44)]):
        add_c(create_cylinder(f"{name}_wire_{w_idx}", 0.005, total_len, (total_len * 0.5, wy, wz), mats["galv_steel"], col, segments=6, rot=(0, math.pi * 0.5, 0)))

    return root


def build_oil_drum_custom(name, loc, mat_body, mats, col, rot_z=0.0):
    """200L industrial ribbed steel oil drum with top rim and bungs."""
    x, y, z = loc
    h = 0.88
    r = 0.29
    create_cylinder(f"{name}_body", r, h, (x, y, z + h * 0.5), mat_body, col, segments=24, rot=(0, 0, rot_z))
    # Rolling hoops
    for hz in (0.02, 0.30, 0.58, 0.86):
        create_cylinder(f"{name}_rib_{hz:.2f}", r + 0.012, 0.028, (x, y, z + hz), mat_body, col, segments=24)
    # Top bungs
    create_cylinder(f"{name}_bung1", 0.028, 0.025, (x + 0.12, y + 0.05, z + h + 0.01), mats["galv_steel"], col, segments=10)
    create_cylinder(f"{name}_bung2", 0.018, 0.022, (x - 0.12, y - 0.04, z + h + 0.01), mats["galv_steel"], col, segments=10)


# =============================================================================
# MAIN SCENE ASSEMBLY
# =============================================================================
def build_scene():
    print("[LOC-04] Clearing scene & downloading Poly Haven CC0 2K assets...")
    clear_scene()

    # 1. Download all real Poly Haven CC0 2K PBR textures
    tex_ids = {
        "brick": "red_brick_03",
        "corrugated": "corrugated_iron_02",
        "ibr": "box_profile_metal_sheet",
        "apron": "hangar_concrete_floor",
        "concrete_wall": "concrete_wall_004",
        "red_earth": "red_laterite_soil_stones",
        "rust_metal": "rusty_metal_02",
        "steel_plate": "metal_plate_02",
        "wood": "rough_wood",
        "shutter": "painted_metal_shutter",
    }
    tex_paths = {}
    for k, aid in tex_ids.items():
        print(f"  -> Texture {k}: {aid}")
        tex_paths[k] = download_polyhaven_texture(aid, res="2k")

    # 2. Download Poly Haven Highveld HDRI
    print("  -> HDRI: kloofendal_48d_partly_cloudy_puresky")
    hdri_path = download_polyhaven_hdri("kloofendal_48d_partly_cloudy_puresky", res="2k")

    # 3. Download Poly Haven CC0 3D models
    model_ids = {
        "barrel": "Barrel_01",
        "crate": "wooden_crate_01",
        "welding_cart": "portable_welding_cart",
        "tool_chest": "metal_tool_chest",
        "vice": "bench_vice_01",
        "lamp": "hanging_industrial_lamp",
        "grass": "grass_medium_01",
        "bush": "wild_rooibos_bush",
        "drill_press": "old_drill_press",
        "hammer": "sledgehammer_01",
    }
    model_paths = {}
    for k, aid in model_ids.items():
        print(f"  -> Model {k}: {aid}")
        model_paths[k] = download_polyhaven_model(aid, res="1k")

    # 4. Generate bespoke weathered signage, hazard stripes, and oil stain decals
    sign_diff, sign_rough = generate_foundry_sign_textures()
    hazard_diff = generate_hazard_stripe_texture()
    oil_stain_diff = generate_oil_stain_texture()

    # 5. Build PBR Materials
    mats = {
        "brick": make_pbr_material("Mat_HarareFacebrick", tex_paths["brick"], uv_scale=(0.55, 0.55), roughness_mult=1.05, normal_strength=1.15, tint=(0.86, 0.58, 0.48), tint_fac=0.35),
        "ibr": make_pbr_material("Mat_IBR_GalvCladding", tex_paths["steel_plate"], uv_scale=(0.45, 0.45), metallic=0.66, roughness_mult=0.72, normal_strength=0.85, tint=(0.66, 0.69, 0.72), tint_fac=0.52),
        "roof_galv": make_pbr_material("Mat_CorrugatedRoof", tex_paths["corrugated"], uv_scale=(0.45, 0.45), metallic=0.64, roughness_mult=0.80, normal_strength=1.0, tint=(0.64, 0.66, 0.68), tint_fac=0.48),
        "shutter": make_pbr_material("Mat_ShutterGalv", tex_paths["shutter"], uv_scale=(0.6, 0.6), metallic=0.65, roughness_mult=0.85, normal_strength=1.0, tint=(0.72, 0.74, 0.76), tint_fac=0.20),
        "apron": make_pbr_material("Mat_ConcreteApron", tex_paths["apron"], uv_scale=(0.24, 0.24), roughness_mult=0.95, normal_strength=1.1),
        "interior_floor": make_pbr_material("Mat_FoundryFloor", tex_paths["apron"], uv_scale=(0.28, 0.28), roughness_mult=0.88, normal_strength=1.1, tint=(0.62, 0.60, 0.58), tint_fac=0.38),
        "concrete_wall": make_pbr_material("Mat_ConcretePrecast", tex_paths["concrete_wall"], uv_scale=(0.45, 0.45), roughness_mult=1.0, normal_strength=1.0),
        "red_earth": make_pbr_material("Mat_HarareRedEarth", tex_paths["red_earth"], uv_scale=(0.35, 0.35), roughness_mult=1.08, normal_strength=1.35, tint=(0.95, 0.56, 0.36), tint_fac=0.32),
        "steel_dark": make_pbr_material("Mat_SteelIBeam", tex_paths["steel_plate"], uv_scale=(0.6, 0.6), metallic=0.82, roughness_mult=0.72, normal_strength=0.8, tint=(0.26, 0.28, 0.31), tint_fac=0.62),
        "steel_plate": make_pbr_material("Mat_SteelPlate", tex_paths["steel_plate"], uv_scale=(0.7, 0.7), metallic=0.78, roughness_mult=0.68, normal_strength=0.9, tint=(0.42, 0.44, 0.46), tint_fac=0.35),
        "steel_rust": make_pbr_material("Mat_WeatheredSteel", tex_paths["rust_metal"], uv_scale=(0.6, 0.6), metallic=0.58, roughness_mult=0.88, normal_strength=1.15),
        "galv_steel": make_pbr_material("Mat_GalvTrim", tex_paths["steel_plate"], uv_scale=(0.8, 0.8), metallic=0.85, roughness_mult=0.55, normal_strength=0.5, tint=(0.76, 0.78, 0.80), tint_fac=0.45),
        "wood": make_pbr_material("Mat_PalletWood", tex_paths["wood"], uv_scale=(0.8, 0.8), roughness_mult=1.0, normal_strength=1.05),
        "sign": make_image_material("Mat_FoundrySign", sign_diff, sign_rough, metallic=0.22, roughness=0.52),
        "hazard": make_image_material("Mat_HazardYellowBlack", hazard_diff, metallic=0.25, roughness=0.45),
        "oil_stain": make_image_material("Mat_OilStain", oil_stain_diff, metallic=0.05, roughness=0.22, alpha_blend=True),
        "cyl_green": make_simple_material("Mat_CylOxygenGreen", color=(0.06, 0.26, 0.14), metallic=0.35, roughness=0.38),
        "cyl_maroon": make_simple_material("Mat_CylAcetyleneMaroon", color=(0.34, 0.06, 0.08), metallic=0.35, roughness=0.40),
        "blue_drum": make_simple_material("Mat_IndustrialBlueDrum", color=(0.07, 0.22, 0.44), metallic=0.45, roughness=0.42),
        "red_drum": make_simple_material("Mat_IndustrialRedDrum", color=(0.48, 0.10, 0.07), metallic=0.45, roughness=0.44),
        "brass": make_simple_material("Mat_BrassRegulator", color=(0.78, 0.58, 0.20), metallic=0.90, roughness=0.32),
        "glow_ember": make_simple_material("Mat_GlowingEmbers", color=(0.85, 0.22, 0.02), roughness=0.85, emission=(1.0, 0.30, 0.03), emission_strength=16.0),
        "glow_molten": make_simple_material("Mat_MoltenMetal", color=(1.0, 0.65, 0.15), roughness=0.3, emission=(1.0, 0.68, 0.16), emission_strength=28.0),
        "crucible_hot": make_simple_material("Mat_HotCrucible", color=(0.24, 0.12, 0.08), roughness=0.75, emission=(0.95, 0.28, 0.04), emission_strength=4.5),
        "lamp_bulb": make_simple_material("Mat_SodiumBulb", color=(1.0, 0.86, 0.58), roughness=0.2, emission=(1.0, 0.78, 0.42), emission_strength=22.0),
    }

    # Translucent fiberglass skylight material
    sky_mat = bpy.data.materials.new("Mat_FiberglassSkylight")
    sky_mat.use_nodes = True
    nt = sky_mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    out_s = nt.nodes.get("Material Output")
    bsdf.inputs["Base Color"].default_value = (0.88, 0.92, 0.85, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.28
    bsdf.inputs["Transmission"].default_value = 0.78
    bsdf.inputs["IOR"].default_value = 1.48
    # Architectural glass trick: let shadow rays pass cleanly through skylight
    lp_s = nt.nodes.new("ShaderNodeLightPath")
    tr_s = nt.nodes.new("ShaderNodeBsdfTransparent")
    tr_s.inputs["Color"].default_value = (0.90, 0.93, 0.86, 1.0)
    mx_s = nt.nodes.new("ShaderNodeMixShader")
    nt.links.new(lp_s.outputs["Is Shadow Ray"], mx_s.inputs["Fac"])
    nt.links.new(bsdf.outputs["BSDF"], mx_s.inputs[1])
    nt.links.new(tr_s.outputs["BSDF"], mx_s.inputs[2])
    nt.links.new(mx_s.outputs["Shader"], out_s.inputs["Surface"])
    mats["skylight"] = sky_mat

    # Dusty industrial factory glass
    glass_mat = bpy.data.materials.new("Mat_FactoryGlass")
    glass_mat.use_nodes = True
    nt_g = glass_mat.node_tree
    bsdf_g = nt_g.nodes.get("Principled BSDF")
    out_g = nt_g.nodes.get("Material Output")
    bsdf_g.inputs["Base Color"].default_value = (0.78, 0.84, 0.86, 1.0)
    bsdf_g.inputs["Roughness"].default_value = 0.16
    bsdf_g.inputs["Transmission"].default_value = 0.85
    bsdf_g.inputs["IOR"].default_value = 1.50
    lp_g = nt_g.nodes.new("ShaderNodeLightPath")
    tr_g = nt_g.nodes.new("ShaderNodeBsdfTransparent")
    tr_g.inputs["Color"].default_value = (0.88, 0.92, 0.94, 1.0)
    mx_g = nt_g.nodes.new("ShaderNodeMixShader")
    nt_g.links.new(lp_g.outputs["Is Shadow Ray"], mx_g.inputs["Fac"])
    nt_g.links.new(bsdf_g.outputs["BSDF"], mx_g.inputs[1])
    nt_g.links.new(tr_g.outputs["BSDF"], mx_g.inputs[2])
    nt_g.links.new(mx_g.outputs["Shader"], out_g.inputs["Surface"])
    mats["glass"] = glass_mat

    # Collections
    col_ground = get_or_create_collection("01_Ground_Exterior")
    col_shell = get_or_create_collection("02_Workshop_Hall")
    col_interior = get_or_create_collection("03_Foundry_Interior")
    col_props = get_or_create_collection("04_Props_Foliage")
    col_lights = get_or_create_collection("05_Lights_Camera")

    # =========================================================================
    # 1. EXTERIOR GROUND, CONCRETE APRON, RED-EARTH HARARE VERGE & DURAWALL
    # =========================================================================
    # Concrete apron slab (X: -9.6 to +15.0, Y: -12.0 to +13.0)
    create_box("Exterior_ConcreteApron", (24.6, 25.0, 0.16), (2.7, 0.5, -0.08), mats["apron"], col_ground, uv_scale=0.16)
    # Interior slightly raised dark concrete foundry floor (Z=0.04)
    create_box("Interior_FoundryFloor", (16.8, 11.8, 0.08), (0.0, 6.0, 0.0), mats["interior_floor"], col_ground, uv_scale=0.22)

    # Concrete kerb separating apron from the red-earth Harare verge on the left & front
    create_box("Apron_Kerb_Left", (0.22, 24.0, 0.14), (-9.65, 0.0, 0.03), mats["concrete_wall"], col_ground, bevel_width=0.015)
    create_box("Apron_Kerb_Front", (25.0, 0.22, 0.14), (2.7, -9.2, 0.03), mats["concrete_wall"], col_ground, bevel_width=0.015)

    # Gently undulating Harare red-earth verge (left side & front beyond kerb)
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=48, y_segments=48, size=75.0)
    rng_g = random.Random(505)
    for v in bm.verts:
        wx = v.co.x
        wy = v.co.y + 8.0
        v.co.x = wx
        v.co.y = wy
        # Keep slightly lower under the concrete apron, rising naturally in the Harare red-earth verge
        if -9.5 < wx < 14.9 and -9.1 < wy < 12.9:
            v.co.z = -0.14
        else:
            bump = 0.055 * math.sin(wx * 0.45) * math.cos(wy * 0.40) + rng_g.uniform(-0.02, 0.02)
            v.co.z = -0.015 + bump
    mesh = bpy.data.meshes.new("Harare_RedEarth_Verge")
    bm.to_mesh(mesh)
    bm.free()
    verge = bpy.data.objects.new("Harare_RedEarth_Verge", mesh)
    verge.data.materials.append(mats["red_earth"])
    apply_box_uv(verge, scale=0.32)
    for p in verge.data.polygons:
        p.use_smooth = True
    link_obj(verge, col_ground)

    # Recessed galvanized steel drainage grate channel across the apron in front of bays
    build_drainage_grate_channel(-8.2, 8.2, -1.45, mats, col_ground)

    # Oil stain decals on the concrete apron near the bays & drums
    for idx, (ox, oy, sx, sy, rot) in enumerate([
        (-3.2, -2.5, 2.1, 1.5, 0.3),
        (2.8, -2.1, 1.7, 1.2, -0.5),
        (-6.2, -3.4, 1.5, 1.1, 0.8),
        (-1.0, -4.6, 2.4, 1.6, 0.15),
    ]):
        bm = bmesh.new()
        bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=0.5)
        mesh = bpy.data.meshes.new(f"OilStain_{idx}")
        bm.to_mesh(mesh)
        bm.free()
        st = bpy.data.objects.new(f"OilStain_{idx}", mesh)
        st.location = (ox, oy, 0.004 + idx * 0.0005)
        st.scale = (sx, sy, 1.0)
        st.rotation_euler = (0, 0, rot)
        st.data.materials.append(mats["oil_stain"])
        # Simple 0..1 planar UV
        bm2 = bmesh.new()
        bm2.from_mesh(st.data)
        uv = bm2.loops.layers.uv.verify()
        for f in bm2.faces:
            for l in f.loops:
                l[uv].uv = (l.vert.co.x + 0.5, l.vert.co.y + 0.5)
        bm2.to_mesh(st.data)
        bm2.free()
        link_obj(st, col_ground)

    # Painted yellow/black hazard bollard posts flanking bays & building corners
    for idx, (bx, by) in enumerate([
        (-5.95, -0.65),
        (-0.08, -0.65),
        (1.08, -0.65),
        (5.78, -0.65),
        (-8.65, -0.70),
        (8.65, -0.70),
    ]):
        build_bollard(f"Bollard_{idx}", (bx, by, 0.0), mats, col_ground)

    # Authentic Harare precast concrete security durawall framing the industrial yard
    build_durawall_run("Durawall_Left", (-12.2, -5.0), (-12.2, 13.5), mats, col_ground)
    build_durawall_run("Durawall_RearLeft", (-12.2, 13.5), (-8.5, 13.5), mats, col_ground)
    build_durawall_run("Durawall_Right", (8.5, 2.2), (32.0, 2.2), mats, col_ground)

    # =========================================================================
    # 2. MAIN WORKSHOP HALL (Msasa / Graniteside Architecture)
    # =========================================================================
    # Dimensions: X in [-8.5, +8.5] (17m wide), Y in [0.0, 12.0] (12m deep)
    # Eave height = 5.40m, Ridge height = 7.20m, Brick lower wall = 2.40m
    WALL_T = 0.28
    BRICK_H = 2.40
    EAVE_H = 5.40
    RIDGE_H = 7.20
    HALF_W = 8.50
    DEPTH = 12.0

    # --- LOWER 2.4m FACEBRICK WALLS + CONCRETE PLINTH & COPING BAND ---
    # Front wall brick piers (leaving Bay 1: X=-5.6..-0.4 and Bay 2: X=+1.4..+5.4 wide open!)
    front_piers = [
        ("FrontBrick_Left", -8.50, -5.60),
        ("FrontBrick_Center", -0.40, 1.40),
        ("FrontBrick_Right", 5.40, 8.50),
    ]
    for pname, x0, x1 in front_piers:
        pw = x1 - x0
        xc = (x0 + x1) * 0.5
        create_box(f"{pname}_plinth", (pw + 0.04, WALL_T + 0.05, 0.24), (xc, 0.0, 0.12), mats["concrete_wall"], col_shell, bevel_width=0.008)
        create_box(pname, (pw, WALL_T, BRICK_H - 0.24), (xc, 0.0, 0.24 + (BRICK_H - 0.24) * 0.5), mats["brick"], col_shell, uv_scale=0.55)
        create_box(f"{pname}_coping", (pw + 0.06, WALL_T + 0.08, 0.10), (xc, 0.0, BRICK_H + 0.05), mats["concrete_wall"], col_shell, bevel_width=0.008)

    # Left, Right & Rear lower 2.4m facebrick walls
    create_box("LeftBrick_Plinth", (WALL_T + 0.05, DEPTH + 0.04, 0.24), (-HALF_W, DEPTH * 0.5, 0.12), mats["concrete_wall"], col_shell)
    create_box("LeftBrick_Wall", (WALL_T, DEPTH, BRICK_H - 0.24), (-HALF_W, DEPTH * 0.5, 0.24 + (BRICK_H - 0.24) * 0.5), mats["brick"], col_shell, uv_scale=0.55)
    create_box("LeftBrick_Coping", (WALL_T + 0.08, DEPTH + 0.06, 0.10), (-HALF_W, DEPTH * 0.5, BRICK_H + 0.05), mats["concrete_wall"], col_shell)

    create_box("RightBrick_Plinth", (WALL_T + 0.05, DEPTH + 0.04, 0.24), (HALF_W, DEPTH * 0.5, 0.12), mats["concrete_wall"], col_shell)
    create_box("RightBrick_Wall", (WALL_T, DEPTH, BRICK_H - 0.24), (HALF_W, DEPTH * 0.5, 0.24 + (BRICK_H - 0.24) * 0.5), mats["brick"], col_shell, uv_scale=0.55)
    create_box("RightBrick_Coping", (WALL_T + 0.08, DEPTH + 0.06, 0.10), (HALF_W, DEPTH * 0.5, BRICK_H + 0.05), mats["concrete_wall"], col_shell)

    create_box("RearBrick_Wall", (HALF_W * 2, WALL_T, BRICK_H), (0.0, DEPTH, BRICK_H * 0.5), mats["brick"], col_shell, uv_scale=0.55)
    create_box("RearBrick_Coping", (HALF_W * 2 + 0.08, WALL_T + 0.08, 0.10), (0.0, DEPTH, BRICK_H + 0.05), mats["concrete_wall"], col_shell)

    # --- UPPER CORRUGATED GALVANIZED IBR STEEL CLADDING (REAL 3D CORRUGATED MESH) ---
    # Front upper facade:
    # 1) Above Bay 1 & Bay 2 (Z = 4.20 to 5.40 + gable slope) -> split into left gable half and right gable half
    # Left half: X from -8.50 to 0.0 (height above Z=4.20 goes from 1.20m at eave to 3.00m at ridge)
    create_corrugated_panel(
        "FrontIBR_UpperLeft",
        8.50,
        3.00,
        (-4.25, -0.10, 4.20),
        (0, 0, 0),
        mats["ibr"],
        col_shell,
        taper_top_z0=EAVE_H - 4.20,
        taper_top_z1=RIDGE_H - 4.20,
    )
    # Right half: X from 0.0 to +8.50
    create_corrugated_panel(
        "FrontIBR_UpperRight",
        8.50,
        3.00,
        (4.25, -0.10, 4.20),
        (0, 0, 0),
        mats["ibr"],
        col_shell,
        taper_top_z0=RIDGE_H - 4.20,
        taper_top_z1=EAVE_H - 4.20,
    )
    # Front pier mid-band IBR cladding around the clerestory windows (Z = 2.48 to 4.20)
    # Center pier between Bay 1 and Bay 2 (solid IBR cladding Z=2.48..4.20)
    create_corrugated_panel("FrontIBR_CenterPier", 1.80, 1.74, (0.50, -0.10, 2.48), (0, 0, 0), mats["ibr"], col_shell)
    # Small corner IBR strips flanking the front clerestory windows
    create_corrugated_panel("FrontIBR_LeftCorner", 0.55, 1.74, (-8.225, -0.10, 2.48), (0, 0, 0), mats["ibr"], col_shell)
    create_corrugated_panel("FrontIBR_LeftInner", 0.45, 1.74, (-5.825, -0.10, 2.48), (0, 0, 0), mats["ibr"], col_shell)
    create_corrugated_panel("FrontIBR_RightInner", 0.45, 1.74, (5.625, -0.10, 2.48), (0, 0, 0), mats["ibr"], col_shell)
    create_corrugated_panel("FrontIBR_RightCorner", 0.55, 1.74, (8.225, -0.10, 2.48), (0, 0, 0), mats["ibr"], col_shell)
    # Strips above front clerestory windows (Z = 3.88 to 4.22)
    create_corrugated_panel("FrontIBR_WinTopL", 1.92, 0.36, (-7.00, -0.10, 3.88), (0, 0, 0), mats["ibr"], col_shell)
    create_corrugated_panel("FrontIBR_WinTopR", 1.92, 0.36, (7.00, -0.10, 3.88), (0, 0, 0), mats["ibr"], col_shell)

    # Left side wall upper IBR cladding (above clerestory windows Z=3.95..5.40 + front/rear solid ends)
    create_corrugated_panel("LeftIBR_TopBand", DEPTH, EAVE_H - 3.92, (-HALF_W - 0.10, DEPTH * 0.5, 3.92), (0, 0, -math.pi * 0.5), mats["ibr"], col_shell)
    create_corrugated_panel("LeftIBR_FrontStrip", 1.40, 1.48, (-HALF_W - 0.10, 0.70, 2.48), (0, 0, -math.pi * 0.5), mats["ibr"], col_shell)
    create_corrugated_panel("LeftIBR_MidPier1", 0.65, 1.48, (-HALF_W - 0.10, 4.15, 2.48), (0, 0, -math.pi * 0.5), mats["ibr"], col_shell)
    create_corrugated_panel("LeftIBR_MidPier2", 0.65, 1.48, (-HALF_W - 0.10, 7.85, 2.48), (0, 0, -math.pi * 0.5), mats["ibr"], col_shell)
    create_corrugated_panel("LeftIBR_RearStrip", 1.25, 1.48, (-HALF_W - 0.10, 11.38, 2.48), (0, 0, -math.pi * 0.5), mats["ibr"], col_shell)

    # Right side wall upper IBR cladding (solid + upper)
    create_corrugated_panel("RightIBR_Upper", DEPTH, EAVE_H - 2.48, (HALF_W + 0.10, DEPTH * 0.5, 2.48), (0, 0, math.pi * 0.5), mats["ibr"], col_shell)

    # Rear wall upper IBR cladding (two gable halves)
    create_corrugated_panel("RearIBR_Left", 8.50, RIDGE_H - 2.48, (-4.25, DEPTH + 0.10, 2.48), (0, 0, math.pi), mats["ibr"], col_shell, taper_top_z0=RIDGE_H - 2.48, taper_top_z1=EAVE_H - 2.48)
    create_corrugated_panel("RearIBR_Right", 8.50, RIDGE_H - 2.48, (4.25, DEPTH + 0.10, 2.48), (0, 0, math.pi), mats["ibr"], col_shell, taper_top_z0=EAVE_H - 2.48, taper_top_z1=RIDGE_H - 2.48)

    # --- CLERESTORY STEEL-FRAMED FACTORY WINDOWS WITH WELDED BURGLAR BARS ---
    # Front pier clerestory windows
    build_clerestory_window("Win_FrontLeft", 1.90, 1.38, (-7.00, 0.0, 2.50), 0.0, mats, col_shell)
    build_clerestory_window("Win_FrontRight", 1.90, 1.38, (7.00, 0.0, 2.50), 0.0, mats, col_shell)
    # Left side wall clerestory windows (3 wide bays, super visible in 3/4 view!)
    build_clerestory_window("Win_Left_1", 2.42, 1.42, (-HALF_W, 2.61, 2.50), -math.pi * 0.5, mats, col_shell)
    build_clerestory_window("Win_Left_2", 3.04, 1.42, (-HALF_W, 6.00, 2.50), -math.pi * 0.5, mats, col_shell)
    build_clerestory_window("Win_Left_3", 2.58, 1.42, (-HALF_W, 9.46, 2.50), -math.pi * 0.5, mats, col_shell)

    # --- PITCHED CORRUGATED STEEL ROOF WITH TRANSLUCENT FIBERGLASS SKYLIGHT STRIPS ---
    roof_slope = math.atan2(RIDGE_H - EAVE_H, HALF_W)  # ~11.95 deg
    slope_len = math.hypot(HALF_W + 0.55, (RIDGE_H - EAVE_H) * ((HALF_W + 0.55) / HALF_W))
    roof_depth = DEPTH + 1.00  # 0.50m front & rear overhang

    # Build left & right pitched roof slopes in 3 Y-bands so the middle band includes translucent skylight strips!
    # Band A: Y=-0.5..3.2 (corrugated steel)
    # Band B: Y=3.2..5.4 (translucent fiberglass skylight strip on both slopes!)
    # Band C: Y=5.4..12.5 (corrugated steel)
    y_bands = [
        ("Front", -0.50, 3.20, mats["roof_galv"]),
        ("Skylight", 3.20, 5.30, mats["skylight"]),
        ("Rear", 5.30, 12.50, mats["roof_galv"]),
    ]
    eave_overhang = 0.55
    eave_z = EAVE_H - eave_overhang * math.tan(roof_slope) + 0.04
    ridge_z = RIDGE_H + 0.05
    for bname, y0, y1, rmat in y_bands:
        create_roof_slope_panel(
            f"Roof_L_{bname}",
            y0, y1,
            -HALF_W - eave_overhang, eave_z,
            0.0, ridge_z,
            rmat, col_shell,
            pitch=0.19, rib_depth=0.032,
        )
        create_roof_slope_panel(
            f"Roof_R_{bname}",
            y0, y1,
            HALF_W + eave_overhang, eave_z,
            0.0, ridge_z,
            rmat, col_shell,
            pitch=0.19, rib_depth=0.032,
        )

    # Galvanized ridge cap & front gable bargeboard flashing
    create_box("Roof_RidgeCap", (0.52, roof_depth + 0.06, 0.12), (0.0, DEPTH * 0.5, RIDGE_H + 0.09), mats["galv_steel"], col_shell, bevel_width=0.015)
    # Front bargeboards along left & right roof gable edges
    create_box("Roof_Barge_L", (slope_len, 0.06, 0.24), (-4.52, -0.52, 6.26), mats["galv_steel"], col_shell, rot=(0, -roof_slope, 0))
    create_box("Roof_Barge_R", (slope_len, 0.06, 0.24), (4.52, -0.52, 6.26), mats["galv_steel"], col_shell, rot=(0, roof_slope, 0))

    # --- GALVANIZED ROOF GUTTERS & DOWNPIPES ---
    for side, gx in [("L", -HALF_W - 0.55), ("R", HALF_W + 0.55)]:
        # Box-profile eave gutter
        create_box(f"Gutter_{side}_Bot", (0.18, roof_depth, 0.025), (gx, DEPTH * 0.5, EAVE_H - 0.20), mats["galv_steel"], col_shell)
        create_box(f"Gutter_{side}_Out", (0.025, roof_depth, 0.16), (gx + (-0.09 if side == "L" else 0.09), DEPTH * 0.5, EAVE_H - 0.12), mats["galv_steel"], col_shell)
        create_box(f"Gutter_{side}_In", (0.025, roof_depth, 0.16), (gx + (0.09 if side == "L" else -0.09), DEPTH * 0.5, EAVE_H - 0.12), mats["galv_steel"], col_shell)
        # Gutter brackets
        for gy in (0.2, 3.0, 6.0, 9.0, 11.8):
            create_box(f"GutterBrkt_{side}_{gy:.1f}", (0.22, 0.03, 0.04), (gx, gy, EAVE_H - 0.22), mats["steel_dark"], col_shell)
        # Downpipes at front & rear corners with swan-neck elbows
        for dy_tag, dy in [("Front", -0.22), ("Rear", DEPTH + 0.15)]:
            wall_x = -HALF_W - 0.22 if side == "L" else HALF_W + 0.22
            # Drop outlet & swan-neck elbow
            create_cylinder(f"Downpipe_Top_{side}_{dy_tag}", 0.055, 0.28, (gx, dy, EAVE_H - 0.34), mats["galv_steel"], col_shell, segments=14)
            create_cylinder(
                f"Downpipe_Neck_{side}_{dy_tag}",
                0.052,
                0.48,
                ((gx + wall_x) * 0.5, dy, EAVE_H - 0.58),
                mats["galv_steel"],
                col_shell,
                segments=14,
                rot=(0, 0.72 if side == "L" else -0.72, 0),
            )
            # Main vertical downpipe clamped to brick/steel wall
            create_cylinder(f"Downpipe_Vert_{side}_{dy_tag}", 0.052, EAVE_H - 0.85, (wall_x, dy, (EAVE_H - 0.85) * 0.5 + 0.12), mats["galv_steel"], col_shell, segments=14)
            # Discharge shoe at bottom
            create_cylinder(f"Downpipe_Shoe_{side}_{dy_tag}", 0.055, 0.22, (wall_x, dy - 0.08, 0.12), mats["galv_steel"], col_shell, segments=14, rot=(0.85, 0, 0))
            # Pipe clamps
            for cz in (1.2, 2.8, 4.2):
                create_box(f"Downpipe_Clamp_{side}_{dy_tag}_{cz:.1f}", (0.14, 0.14, 0.035), (wall_x, dy, cz), mats["steel_dark"], col_shell)

    # --- WIDE-OPEN ROLLED-UP CORRUGATED GALVANIZED SHUTTER BAY DOORS ---
    build_shutter_bay("ShutterBay_Main", 5.20, 4.20, -3.00, 0.0, mats, col_shell)
    build_shutter_bay("ShutterBay_Secondary", 4.00, 4.00, 3.40, 0.0, mats, col_shell)

    # --- WEATHERED PAINTED METAL SIGN: "BHEKI'S FOUNDRY — MSASA" ---
    sign_w, sign_h = 6.60, 1.48
    sign_x, sign_y, sign_z = -0.60, -0.26, 5.56
    # Backing steel frame & mounting standoffs
    create_box("Sign_BackingFrame", (sign_w + 0.12, 0.08, sign_h + 0.12), (sign_x, sign_y + 0.05, sign_z), mats["steel_dark"], col_shell, bevel_width=0.008)
    for sx in (-2.8, 0.0, 2.8):
        for sz in (-0.52, 0.52):
            create_box(f"Sign_Bracket_{sx:.1f}_{sz:.1f}", (0.06, 0.22, 0.06), (sign_x + sx, sign_y + 0.14, sign_z + sz), mats["steel_dark"], col_shell)
    # Sign face with exact 0..1 planar UV so text renders crisp & unstretched
    bm = bmesh.new()
    v0 = bm.verts.new((-sign_w * 0.5, 0.0, -sign_h * 0.5))
    v1 = bm.verts.new((sign_w * 0.5, 0.0, -sign_h * 0.5))
    v2 = bm.verts.new((sign_w * 0.5, 0.0, sign_h * 0.5))
    v3 = bm.verts.new((-sign_w * 0.5, 0.0, sign_h * 0.5))
    face = bm.faces.new((v0, v1, v2, v3))
    uv_l = bm.loops.layers.uv.verify()
    uvs = [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]
    for loop, uv_co in zip(face.loops, uvs):
        loop[uv_l].uv = uv_co
    mesh = bpy.data.meshes.new("Foundry_SignBoard")
    bm.to_mesh(mesh)
    bm.free()
    sign_obj = bpy.data.objects.new("Foundry_SignBoard", mesh)
    sign_obj.location = (sign_x, sign_y, sign_z)
    sign_obj.data.materials.append(mats["sign"])
    link_obj(sign_obj, col_shell)

    # =========================================================================
    # 3. FOUNDRY INTERIOR: I-BEAM TRUSSES, BRIDGE CRANE, FORGE, BENCHES, GAS RACK
    # =========================================================================
    # Exposed dark-grey steel I-beam columns & pitched roof trusses
    for ty in (0.35, 4.00, 8.00, 11.65):
        for side, cx in [("L", -HALF_W + 0.28), ("R", HALF_W - 0.28)]:
            # Vertical steel I-beam column
            create_ibeam(f"Col_{side}_{ty:.1f}", EAVE_H - 0.15, 0.22, 0.24, 0.024, 0.016, (cx, ty, (EAVE_H - 0.15) * 0.5 + 0.04), (0, math.pi * 0.5, 0), mats["steel_dark"], col_interior)
            create_box(f"ColBase_{side}_{ty:.1f}", (0.38, 0.38, 0.04), (cx, ty, 0.06), mats["steel_dark"], col_interior)

        # Horizontal bottom truss chord spanning across the hall
        span = (HALF_W - 0.28) * 2.0
        create_ibeam(f"TrussBot_{ty:.1f}", span, 0.14, 0.16, 0.018, 0.012, (0.0, ty, EAVE_H - 0.18), (0, 0, 0), mats["steel_dark"], col_interior)
        # Sloped top chords
        rafter_len = math.hypot(HALF_W - 0.28, RIDGE_H - EAVE_H)
        create_ibeam(f"TrussTopL_{ty:.1f}", rafter_len, 0.14, 0.16, 0.018, 0.012, (-(HALF_W - 0.28) * 0.5, ty, (EAVE_H + RIDGE_H) * 0.5 - 0.16), (0, -roof_slope, 0), mats["steel_dark"], col_interior)
        create_ibeam(f"TrussTopR_{ty:.1f}", rafter_len, 0.14, 0.16, 0.018, 0.012, ((HALF_W - 0.28) * 0.5, ty, (EAVE_H + RIDGE_H) * 0.5 - 0.16), (0, roof_slope, 0), mats["steel_dark"], col_interior)
        # Vertical kingpost & web struts
        for sx in (-5.2, -2.6, 0.0, 2.6, 5.2):
            top_z = RIDGE_H - 0.18 - abs(sx) * math.tan(roof_slope)
            bot_z = EAVE_H - 0.18
            sh = max(0.25, top_z - bot_z)
            create_box(f"TrussStrut_{ty:.1f}_{sx:.1f}", (0.07, 0.07, sh), (sx, ty, bot_z + sh * 0.5), mats["steel_dark"], col_interior)

    # Overhead yellow-and-black hazard-striped steel bridge crane on rails (right in sightline!)
    build_bridge_crane(y_pos=2.65, z_rail=3.55, span_x=(HALF_W - 0.50) * 2.0, mats=mats, col=col_interior)

    # Glowing forge / crucible hearth (focal interior centerpiece visible through Bay 1)
    build_forge_hearth((-2.60, 5.85, 0.04), mats, col_interior)

    # Heavy steel welding benches
    build_welding_bench("WeldingBench_Main", (-4.45, 3.15, 0.04), 0.12, mats, col_interior)
    build_welding_bench("WeldingBench_Right", (3.05, 4.65, 0.04), -0.18, mats, col_interior)

    # Welded steel rack with Oxygen/Acetylene gas cylinders (visible inside near central pier)
    build_gas_cylinder_rack("GasCylinderRack", (-0.10, 2.35, 0.04), -0.35, mats, col_interior)

    # Stacked steel I-beams & rebar bundles (both inside Bay 2 and on exterior right apron)
    build_steel_stock_stack("SteelStock_Interior", (3.35, 2.15, 0.04), 0.06, mats, col_interior)
    build_steel_stock_stack("SteelStock_Exterior", (7.10, -2.95, 0.0), -0.22, mats, col_props)

    # Wooden pallets (inside and outside)
    build_wooden_pallet("Pallet_Ext_1", (-6.95, -2.55, 0.0), 0.14, mats, col_props)
    build_wooden_pallet("Pallet_Ext_2", (-6.95, -2.55, 0.14), 0.11, mats, col_props)
    build_wooden_pallet("Pallet_Int_1", (-6.45, 5.20, 0.04), 0.05, mats, col_interior)
    build_wooden_pallet("Pallet_Int_2", (5.85, 5.60, 0.04), -0.10, mats, col_interior)

    # Custom 200L painted steel oil drums (blue & weathered red)
    build_oil_drum_custom("Drum_Blue_Ext1", (-7.95, -1.05, 0.0), mats["blue_drum"], mats, col_props, rot_z=0.3)
    build_oil_drum_custom("Drum_Red_Ext2", (-7.30, -0.88, 0.0), mats["red_drum"], mats, col_props, rot_z=1.1)
    build_oil_drum_custom("Drum_Blue_Int1", (-6.85, 2.55, 0.04), mats["blue_drum"], mats, col_interior, rot_z=0.6)
    build_oil_drum_custom("Drum_Red_Int2", (6.45, 3.25, 0.04), mats["red_drum"], mats, col_interior, rot_z=2.0)

    # =========================================================================
    # 4. REAL POLY HAVEN CC0 3D MODELS (GROUNDED VIA BOUNDING BOX)
    # =========================================================================
    print("[LOC-04] Importing & grounding Poly Haven CC0 3D models...")
    # Industrial barrels
    import_gltf_asset(model_paths["barrel"], "PH_Barrel_Ext1", col_props, loc=(6.25, -1.05, 0.0), rot_z=0.4, scale=1.0, ground_z=0.0)
    import_gltf_asset(model_paths["barrel"], "PH_Barrel_Int1", col_interior, loc=(-6.25, 2.25, 0.04), rot_z=1.8, scale=1.0, ground_z=0.04)
    import_gltf_asset(model_paths["barrel"], "PH_Barrel_Int2", col_interior, loc=(5.85, 3.45, 0.04), rot_z=2.6, scale=1.0, ground_z=0.04)

    # Wooden crates grounded cleanly on top of wooden pallets
    import_gltf_asset(model_paths["crate"], "PH_Crate_Ext1", col_props, loc=(-6.95, -2.55, 0.28), rot_z=0.18, scale=0.95, ground_z=0.28)
    import_gltf_asset(model_paths["crate"], "PH_Crate_Int1", col_interior, loc=(-6.45, 5.20, 0.18), rot_z=-0.08, scale=1.0, ground_z=0.18)
    import_gltf_asset(model_paths["crate"], "PH_Crate_Int2", col_interior, loc=(5.85, 5.60, 0.18), rot_z=0.25, scale=0.95, ground_z=0.18)

    # Portable oxy-acetylene welding cart near the main welding bench
    import_gltf_asset(model_paths["welding_cart"], "PH_WeldingCart", col_interior, loc=(-1.75, 2.75, 0.04), rot_z=-0.65, scale=1.05, ground_z=0.04)

    # Heavy red metal tool chest beside welding bench
    import_gltf_asset(model_paths["tool_chest"], "PH_ToolChest", col_interior, loc=(-5.85, 3.65, 0.04), rot_z=0.35, scale=1.0, ground_z=0.04)

    # Bench vice & sledgehammer grounded cleanly on the main welding bench top (Z = 0.04 + 0.88 = 0.92)
    import_gltf_asset(model_paths["vice"], "PH_BenchVice", col_interior, loc=(-5.05, 2.82, 0.92), rot_z=-0.25, scale=1.15, ground_z=0.92)
    import_gltf_asset(model_paths["hammer"], "PH_Sledgehammer", col_interior, loc=(-3.80, 3.18, 0.92), rot_z=0.75, scale=1.0, ground_z=0.92)

    # Old industrial drill press inside right bay
    import_gltf_asset(model_paths["drill_press"], "PH_DrillPress", col_interior, loc=(1.45, 5.25, 0.04), rot_z=-0.45, scale=1.05, ground_z=0.04)

    # Hanging industrial high-bay lamps suspended from trusses (Z = 4.65)
    lamp_positions = [
        (-4.0, 2.2), (-0.6, 2.2), (3.4, 2.2),
        (-4.0, 6.2), (0.0, 6.2), (3.8, 6.2),
    ]
    for idx, (lx, ly) in enumerate(lamp_positions):
        import_gltf_asset(model_paths["lamp"], f"PH_HighBayLamp_{idx}", col_interior, loc=(lx, ly, 4.55), rot_z=0.0, scale=1.35, ground_z=4.55)
        # Steel conduit drop rod connecting lamp to truss
        create_cylinder(f"LampRod_{idx}", 0.015, 0.90, (lx, ly, 5.25), mats["steel_dark"], col_interior, segments=8)
        # Warm glowing sodium-vapor bulb inside lamp reflector
        create_cylinder(f"LampBulb_{idx}", 0.075, 0.12, (lx, ly, 4.62), mats["lamp_bulb"], col_interior, segments=12)

    # Dry golden Highveld grass tufts & scrub bushes along the Harare red-earth verge (grounded cleanly!)
    dry_gold_tint = (0.76, 0.58, 0.24)
    grass_spots = [
        (-10.2, -1.2, 1.45), (-10.8, -3.2, 1.60), (-10.2, -5.2, 1.55),
        (-11.2, -7.2, 1.65), (-9.8, -9.5, 1.55), (-7.8, -9.7, 1.55),
        (-5.6, -9.7, 1.50), (-10.4, 1.2, 1.50), (-10.9, 4.0, 1.55),
        (11.5, 1.6, 1.50),
    ]
    rng_f = random.Random(909)
    tuft_variants = [
        ["large_a", "mid_a"],
        ["large_b", "tall_a"],
        ["large_c", "mid_b"],
        ["tall_b", "small_a"],
    ]
    for idx, (gx, gy, gs) in enumerate(grass_spots):
        gz = -0.04 + 0.04 * math.sin(gx * 0.55) * math.cos(gy * 0.45)
        import_gltf_asset(
            model_paths["grass"],
            f"Harare_DryGrass_{idx}",
            col_props,
            loc=(gx, gy, gz),
            rot_z=rng_f.uniform(0, math.tau),
            scale=gs * 1.45,
            ground_z=gz - 0.02,
            tint_color=dry_gold_tint,
            tint_strength=0.68,
            name_filter=tuft_variants[idx % len(tuft_variants)],
        )

    bush_spots = [
        (-11.4, -3.4, 1.15), (-11.2, 1.6, 1.25), (-10.8, -7.8, 1.10), (-11.5, 6.2, 1.15),
    ]
    bush_variants = [["bush_a"], ["bush_b"], ["bush_c"], ["bush_d"]]
    for idx, (bx, by, bs) in enumerate(bush_spots):
        bz = -0.04 + 0.04 * math.sin(bx * 0.55) * math.cos(by * 0.45)
        import_gltf_asset(
            model_paths["bush"],
            f"Harare_DryBush_{idx}",
            col_props,
            loc=(bx, by, bz),
            rot_z=rng_f.uniform(0, math.tau),
            scale=bs,
            ground_z=bz - 0.03,
            tint_color=(0.58, 0.48, 0.24),
            tint_strength=0.52,
            name_filter=bush_variants[idx % len(bush_variants)],
        )

    # =========================================================================
    # 5. LIGHTING: HIGHVELD SUN + POLY HAVEN SKY HDRI + WARM INTERIOR FORGE/SODIUM
    # =========================================================================
    world = bpy.data.worlds.new("Harare_Highveld_World")
    bpy.context.scene.world = world
    world.use_nodes = True
    wnt = world.node_tree
    wnt.nodes.clear()

    w_out = wnt.nodes.new("ShaderNodeOutputWorld")
    w_bg = wnt.nodes.new("ShaderNodeBackground")
    w_bg.inputs["Strength"].default_value = 1.15
    w_env = wnt.nodes.new("ShaderNodeTexEnvironment")
    w_env.image = load_image_cached(hdri_path, "Linear")
    w_mp = wnt.nodes.new("ShaderNodeMapping")
    w_mp.inputs["Rotation"].default_value = (0.0, 0.0, math.radians(125.0))
    w_tc = wnt.nodes.new("ShaderNodeTexCoord")

    wnt.links.new(w_tc.outputs["Generated"], w_mp.inputs["Vector"])
    wnt.links.new(w_mp.outputs["Vector"], w_env.inputs["Vector"])
    wnt.links.new(w_env.outputs["Color"], w_bg.inputs["Color"])
    wnt.links.new(w_bg.outputs["Background"], w_out.inputs["Surface"])
    if hasattr(world, "cycles"):
        world.cycles.sampling_method = "MANUAL"
        world.cycles.sample_map_resolution = 512

    # Bright Harare Highveld Sun Light (angled from front-left-above to carve crisp architectural relief)
    sun_data = bpy.data.lights.new("Highveld_Sun", type="SUN")
    sun_data.energy = 3.8
    sun_data.color = (1.0, 0.95, 0.87)
    sun_data.angle = math.radians(1.1)
    sun_obj = bpy.data.objects.new("Highveld_Sun", sun_data)
    sun_obj.rotation_euler = Euler((math.radians(46.0), math.radians(12.0), math.radians(-38.0)))
    link_obj(sun_obj, col_lights)

    # Warm glowing forge hearth point & area lights
    forge_pt = bpy.data.lights.new("Forge_Glow_Point", type="POINT")
    forge_pt.energy = 420.0
    forge_pt.color = (1.0, 0.42, 0.08)
    forge_pt.shadow_soft_size = 0.35
    forge_pt_obj = bpy.data.objects.new("Forge_Glow_Point", forge_pt)
    forge_pt_obj.location = (-2.60, 5.55, 1.55)
    link_obj(forge_pt_obj, col_lights)

    forge_fill = bpy.data.lights.new("Forge_Glow_Area", type="AREA")
    forge_fill.energy = 260.0
    forge_fill.color = (1.0, 0.52, 0.14)
    forge_fill.size = 1.2
    forge_fill_obj = bpy.data.objects.new("Forge_Glow_Area", forge_fill)
    forge_fill_obj.location = (-2.60, 5.10, 1.45)
    forge_fill_obj.rotation_euler = Euler((math.radians(78.0), 0.0, 0.0))
    link_obj(forge_fill_obj, col_lights)

    # Warm sodium-vapor interior high-bay area lights (3 broad lamps illuminating crane, trusses & work floor)
    for idx, (lx, ly, lz, en) in enumerate([(-3.2, 2.2, 4.18, 780.0), (0.0, 4.8, 4.35, 720.0), (3.4, 2.6, 4.18, 780.0)]):
        l_data = bpy.data.lights.new(f"SodiumBayLight_{idx}", type="AREA")
        l_data.energy = en
        l_data.color = (1.0, 0.82, 0.54)
        l_data.size = 1.8
        l_obj = bpy.data.objects.new(f"SodiumBayLight_{idx}", l_data)
        l_obj.location = (lx, ly, lz)
        l_obj.rotation_euler = (0.0, 0.0, 0.0)
        link_obj(l_obj, col_lights)

    # =========================================================================
    # 6. CAMERA (3/4 ARCHITECTURAL HERO SHOT — EXTERIOR APRON LOOKING INTO BAYS)
    # =========================================================================
    cam_data = bpy.data.cameras.new("Hero_Camera")
    cam_data.lens = 26.0
    cam_data.sensor_width = 36.0
    cam_data.clip_start = 0.1
    cam_data.clip_end = 250.0
    cam_obj = bpy.data.objects.new("Hero_Camera", cam_data)
    cam_obj.location = Vector((-12.2, -13.0, 2.50))
    target = Vector((-0.7, 1.8, 2.50))
    direction = target - cam_obj.location
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    link_obj(cam_obj, col_lights)
    bpy.context.scene.camera = cam_obj

    # =========================================================================
    # 7. CYCLES CPU RENDER SETTINGS (Blender 3.4.1 — no OIDN)
    # =========================================================================
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    fast_preview = os.environ.get("FAST_PREVIEW", "0") == "1"
    scene.cycles.samples = 12 if fast_preview else 56
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.08
    scene.cycles.adaptive_min_samples = 8
    scene.cycles.use_denoising = False
    scene.cycles.max_bounces = 6
    scene.cycles.diffuse_bounces = 2
    scene.cycles.glossy_bounces = 1
    scene.cycles.transmission_bounces = 2
    scene.cycles.transparent_max_bounces = 2
    scene.cycles.volume_bounces = 0
    scene.cycles.caustics_reflective = False
    scene.cycles.caustics_refractive = False
    scene.cycles.use_auto_tile = False
    scene.cycles.sample_clamp_indirect = 8.0

    scene.render.resolution_x = 640 if fast_preview else 1280
    scene.render.resolution_y = 360 if fast_preview else 720
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = OUTPUT_PNG

    # Filmic Medium High Contrast
    scene.view_settings.view_transform = "Filmic"
    scene.view_settings.look = "Medium High Contrast"
    scene.view_settings.exposure = 0.10
    scene.view_settings.gamma = 1.0

    print(f"[LOC-04] Rendering Cycles preview to {OUTPUT_PNG} (1280x720, 56 samples)...")
    bpy.ops.render.render(write_still=True)

    if fast_preview:
        print(f"[LOC-04] FAST_PREVIEW complete -> {OUTPUT_PNG}")
        return

    # Pack all textures & export final GLB
    print(f"[LOC-04] Packing images and exporting GLB to {OUTPUT_GLB}...")
    bpy.ops.file.pack_all()
    bpy.ops.export_scene.gltf(
        filepath=OUTPUT_GLB,
        export_format="GLB",
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="JPEG",
        export_lights=True,
        export_cameras=True,
        export_yup=True,
    )

    glb_mb = os.path.getsize(OUTPUT_GLB) / (1024 * 1024)
    png_kb = os.path.getsize(OUTPUT_PNG) / 1024
    print(f"[LOC-04] DONE! GLB={glb_mb:.2f} MB | PNG={png_kb:.1f} KB")


if __name__ == "__main__":
    build_scene()
