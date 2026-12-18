#!/usr/bin/env python3
"""
LOC-04 Msasa Fuel Depot (NOIC / Beira-Feruka-Msasa Pipeline Depot, Harare)
Photorealistic 3D Blender PBR Scene Builder.

Builds the real Harare Msasa Fuel Depot scene from photographic reference:
- Wide dark weathered asphalt forecourt with diagonal galvanized steel slatted drainage trench
- Row of 3 detailed cylindrical bulk fuel tanker trailers at Bay 2 loading gantries
- Bay 2 steel loading gantry canopy, elevated platforms, articulated loading arms, flexible hoses, bollards
- 4 massive white vertical cylindrical bulk fuel storage tanks with red/yellow hazard bands,
  external steel spiral staircases, top safety railings, and silver/red/yellow pipe manifolds
  inside a concrete containment bund
- Tall galvanized steel lattice high-mast floodlight towers and slender streetlight poles
- Corrugated grey/blue steel depot control shed
- Chain-link security perimeter fence with barbed-wire top arms, red-earth verge, and Msasa/Eucalyptus trees
- Poly Haven CC0 2K PBR textures, CC0 3D props, and kloofendal_48d_partly_cloudy_puresky HDRI
"""

import os
import sys
import math
import json
import random
import subprocess
import concurrent.futures
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler
from PIL import Image, ImageDraw, ImageFont

# ---------------------------------------------------------------------------
# PATHS & CONSTANTS
# ---------------------------------------------------------------------------
CACHE_DIR = "/tmp/pbr_cache_v2_loc04_depot"
GEN_TEX_DIR = os.path.join(CACHE_DIR, "generated_textures")
GLB_OUT = "/working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d/output/loc04/msasa_fuel_depot.glb"
PNG_OUT = "/working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d/output/loc04/preview_loc04_msasa_fuel_depot.png"
UA = "Mozilla/5.0 (compatible; Google-Agent; +https://developers.google.com/crawling/docs/crawlers-fetchers/google-agent)"

os.makedirs(CACHE_DIR, exist_ok=True)
os.makedirs(GEN_TEX_DIR, exist_ok=True)
os.makedirs(os.path.dirname(GLB_OUT), exist_ok=True)
os.makedirs(os.path.dirname(PNG_OUT), exist_ok=True)

# ---------------------------------------------------------------------------
# 1. POLY HAVEN CC0 ASSET DOWNLOADER (IDEMPOTENT CACHE)
# ---------------------------------------------------------------------------
def _curl_json(url):
    out = subprocess.check_output(["curl", "-sSL", "--retry", "3", "-A", UA, url]).decode()
    return json.loads(out)

def _download_file(url, dst):
    if os.path.exists(dst) and os.path.getsize(dst) > 1000:
        return dst
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    tmp = dst + ".part"
    subprocess.check_call(["curl", "-sSL", "--retry", "3", "-A", UA, "-o", tmp, url])
    os.replace(tmp, dst)
    return dst

def ensure_polyhaven_assets():
    """Ensure all required Poly Haven CC0 2K PBR textures, HDRI, and 3D props are cached."""
    tasks = []

    hdri_path = os.path.join(CACHE_DIR, "hdri", "kloofendal_48d_partly_cloudy_puresky_2k.hdr")
    if not (os.path.exists(hdri_path) and os.path.getsize(hdri_path) > 10000):
        hdri_data = _curl_json("https://api.polyhaven.com/files/kloofendal_48d_partly_cloudy_puresky")
        tasks.append((hdri_data["hdri"]["2k"]["hdr"]["url"], hdri_path))

    textures = [
        "asphalt_02",
        "brushed_concrete",
        "metal_plate",
        "rusty_metal",
        "corrugated_iron",
        "gravel_concrete",
        "red_laterite_soil_stones",
    ]
    for tex in textures:
        tex_dir = os.path.join(CACHE_DIR, "textures", tex)
        diff_jpg = os.path.join(tex_dir, f"{tex}_Diffuse_2k.jpg")
        diff_png = os.path.join(tex_dir, f"{tex}_Diffuse_2k.png")
        if os.path.exists(diff_jpg) or os.path.exists(diff_png):
            continue
        data = _curl_json(f"https://api.polyhaven.com/files/{tex}")
        for map_name in ("Diffuse", "Rough", "nor_gl", "Metal"):
            if map_name in data and "2k" in data[map_name]:
                fmt = "jpg" if "jpg" in data[map_name]["2k"] else ("png" if "png" in data[map_name]["2k"] else None)
                if fmt:
                    url = data[map_name]["2k"][fmt]["url"]
                    dst = os.path.join(tex_dir, f"{tex}_{map_name}_2k.{fmt}")
                    tasks.append((url, dst))

    models = [
        "Barrel_01",
        "korean_fire_extinguisher_01",
        "fire_hydrant",
        "power_box_01",
        "concrete_road_barrier",
    ]
    for mdl in models:
        gltf_dst = os.path.join(CACHE_DIR, "models", mdl, f"{mdl}.gltf")
        if os.path.exists(gltf_dst) and os.path.getsize(gltf_dst) > 1000:
            continue
        data = _curl_json(f"https://api.polyhaven.com/files/{mdl}")
        gltf_entry = data["gltf"]["1k"]["gltf"]
        base_dir = os.path.join(CACHE_DIR, "models", mdl)
        tasks.append((gltf_entry["url"], gltf_dst))
        for rel_path, info in gltf_entry.get("include", {}).items():
            tasks.append((info["url"], os.path.join(base_dir, rel_path)))

    if tasks:
        print(f"[PolyHaven] Downloading {len(tasks)} missing files...")
        with concurrent.futures.ThreadPoolExecutor(max_workers=8) as ex:
            futs = [ex.submit(_download_file, u, d) for u, d in tasks]
            for f in concurrent.futures.as_completed(futs):
                f.result()
    print("[PolyHaven] All CC0 assets verified in cache.")


# ---------------------------------------------------------------------------
# 2. PROCEDURAL SIGNAGE & CHAIN-LINK TEXTURE GENERATOR (PIL)
# ---------------------------------------------------------------------------
def _load_font(size):
    for p in (
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
        "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf",
        "/usr/share/fonts/truetype/freefont/FreeSansBold.ttf",
    ):
        if os.path.exists(p):
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()

def generate_depot_textures():
    """Generate crisp industrial signage, hazard chevrons, and transparent chain-link mesh."""
    paths = {}

    # A. Bay 2 Overhead Canopy Sign
    p_bay2 = os.path.join(GEN_TEX_DIR, "bay2_sign.png")
    img = Image.new("RGB", (1024, 256), (235, 190, 18))
    d = ImageDraw.Draw(img)
    # Hazard black diagonal stripes on left & right edges
    for x in range(-256, 256, 36):
        d.polygon([(x, 0), (x + 18, 0), (x + 18 - 128, 256), (x - 128, 256)], fill=(20, 20, 22))
    for x in range(860, 1280, 36):
        d.polygon([(x, 0), (x + 18, 0), (x + 18 - 128, 256), (x - 128, 256)], fill=(20, 20, 22))
    # Inner yellow panel with thick dark border
    d.rectangle([135, 14, 889, 242], fill=(242, 196, 18), outline=(18, 18, 20), width=10)
    f_big = _load_font(92)
    f_sub = _load_font(34)
    f_red = _load_font(28)
    d.text((512, 74), "BAY 2", fill=(18, 18, 20), font=f_big, anchor="mm")
    d.text((512, 148), "NOIC MSASA FUEL DEPOT  |  HARARE", fill=(20, 22, 26), font=f_sub, anchor="mm")
    d.rectangle([215, 182, 809, 228], fill=(196, 24, 24))
    d.text((512, 205), "DANGER - HIGHLY FLAMMABLE - NO SMOKING", fill=(250, 250, 250), font=f_red, anchor="mm")
    img.save(p_bay2)
    paths["bay2_sign"] = p_bay2

    # B. Danger / Control Shed Sign
    p_ctrl = os.path.join(GEN_TEX_DIR, "control_sign.png")
    img = Image.new("RGB", (768, 256), (22, 52, 92))
    d = ImageDraw.Draw(img)
    d.rectangle([10, 10, 758, 246], outline=(245, 245, 245), width=8)
    d.rectangle([18, 18, 750, 92], fill=(200, 28, 24))
    d.text((384, 55), "NOIC  |  MSASA DEPOT", fill=(255, 255, 255), font=_load_font(44), anchor="mm")
    d.text((384, 145), "LOADING CONTROL OFFICE", fill=(248, 248, 248), font=_load_font(40), anchor="mm")
    d.text((384, 202), "BEIRA - FERUKA - MSASA PIPELINE", fill=(240, 200, 35), font=_load_font(28), anchor="mm")
    img.save(p_ctrl)
    paths["control_sign"] = p_ctrl

    # C. Red/White Reflective Hazard Chevron Bumper Texture
    p_chev = os.path.join(GEN_TEX_DIR, "hazard_chevron.png")
    img = Image.new("RGB", (512, 128), (242, 242, 240))
    d = ImageDraw.Draw(img)
    for x in range(-128, 640, 64):
        d.polygon([(x, 0), (x + 32, 0), (x + 32 + 64, 128), (x + 64, 128)], fill=(215, 28, 22))
    img.save(p_chev)
    paths["hazard_chevron"] = p_chev

    # D. Yellow/Black Bollard Stripe Texture
    p_yblk = os.path.join(GEN_TEX_DIR, "yellow_black_stripe.png")
    img = Image.new("RGB", (256, 512), (240, 190, 15))
    d = ImageDraw.Draw(img)
    for y in range(0, 512, 96):
        d.rectangle([0, y, 256, y + 42], fill=(22, 22, 24))
    img.save(p_yblk)
    paths["yellow_black_stripe"] = p_yblk

    # E. Transparent Galvanized Chain-Link Fence Mesh (Alpha PNG)
    p_cl = os.path.join(GEN_TEX_DIR, "chainlink_mesh.png")
    sz = 512
    img = Image.new("RGBA", (sz, sz), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    step = 32
    wire_col = (155, 162, 168, 255)
    for offset in range(-sz, sz * 2, step):
        d.line([(offset, 0), (offset + sz, sz)], fill=wire_col, width=4)
        d.line([(offset, sz), (offset + sz, 0)], fill=wire_col, width=4)
    img.save(p_cl)
    paths["chainlink_mesh"] = p_cl

    return paths


# ---------------------------------------------------------------------------
# 3. SCENE RESET & MATERIAL LIBRARY
# ---------------------------------------------------------------------------
def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = 'METRIC'
    scene.unit_settings.scale_length = 1.0

def _find_tex_file(tex_name, map_name):
    tex_dir = os.path.join(CACHE_DIR, "textures", tex_name)
    for ext in ("jpg", "png", "exr"):
        p = os.path.join(tex_dir, f"{tex_name}_{map_name}_2k.{ext}")
        if os.path.exists(p):
            return p
    return None

def _load_image(path, colorspace='sRGB'):
    img = bpy.data.images.load(path, check_existing=True)
    try:
        img.colorspace_settings.name = colorspace
    except Exception:
        pass
    return img

def make_pbr_mat(name, tex_name, uv_scale=(1.0, 1.0), tint=None, tint_fac=0.0,
                 hsv_val=1.0, hsv_sat=1.0, rough_add=0.0, rough_mul=1.0,
                 metallic_override=None, normal_strength=0.8):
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
    tex_coord.location = (-900, 0)
    mapping = nt.nodes.new("ShaderNodeMapping")
    mapping.location = (-700, 0)
    mapping.inputs["Scale"].default_value = (uv_scale[0], uv_scale[1], 1.0)
    nt.links.new(tex_coord.outputs["UV"], mapping.inputs["Vector"])

    # Diffuse
    diff_p = _find_tex_file(tex_name, "Diffuse")
    if diff_p:
        tex_d = nt.nodes.new("ShaderNodeTexImage")
        tex_d.image = _load_image(diff_p, 'sRGB')
        tex_d.location = (-440, 260)
        nt.links.new(mapping.outputs["Vector"], tex_d.inputs["Vector"])
        col_sock = tex_d.outputs["Color"]

        if hsv_val != 1.0 or hsv_sat != 1.0:
            hsv = nt.nodes.new("ShaderNodeHueSaturation")
            hsv.location = (-160, 260)
            hsv.inputs["Saturation"].default_value = hsv_sat
            hsv.inputs["Value"].default_value = hsv_val
            nt.links.new(col_sock, hsv.inputs["Color"])
            col_sock = hsv.outputs["Color"]

        if tint is not None and tint_fac > 0.0:
            mix = nt.nodes.new("ShaderNodeMixRGB")
            mix.blend_type = 'MIX'
            mix.location = (40, 260)
            mix.inputs["Fac"].default_value = tint_fac
            mix.inputs["Color2"].default_value = (*tint, 1.0)
            nt.links.new(col_sock, mix.inputs["Color1"])
            col_sock = mix.outputs["Color"]

        nt.links.new(col_sock, bsdf.inputs["Base Color"])
    elif tint is not None:
        bsdf.inputs["Base Color"].default_value = (*tint, 1.0)

    # Roughness
    rough_p = _find_tex_file(tex_name, "Rough")
    if rough_p:
        tex_r = nt.nodes.new("ShaderNodeTexImage")
        tex_r.image = _load_image(rough_p, 'Non-Color')
        tex_r.location = (-440, -20)
        nt.links.new(mapping.outputs["Vector"], tex_r.inputs["Vector"])
        r_sock = tex_r.outputs["Color"]
        if rough_mul != 1.0 or rough_add != 0.0:
            m1 = nt.nodes.new("ShaderNodeMath")
            m1.operation = 'MULTIPLY_ADD'
            m1.use_clamp = True
            m1.location = (-120, -20)
            m1.inputs[1].default_value = rough_mul
            m1.inputs[2].default_value = rough_add
            nt.links.new(r_sock, m1.inputs[0])
            r_sock = m1.outputs["Value"]
        nt.links.new(r_sock, bsdf.inputs["Roughness"])
    else:
        bsdf.inputs["Roughness"].default_value = max(0.05, min(0.95, 0.5 * rough_mul + rough_add))

    # Metallic
    if metallic_override is not None:
        bsdf.inputs["Metallic"].default_value = metallic_override
    else:
        met_p = _find_tex_file(tex_name, "Metal")
        if met_p:
            tex_m = nt.nodes.new("ShaderNodeTexImage")
            tex_m.image = _load_image(met_p, 'Non-Color')
            tex_m.location = (-440, -280)
            nt.links.new(mapping.outputs["Vector"], tex_m.inputs["Vector"])
            nt.links.new(tex_m.outputs["Color"], bsdf.inputs["Metallic"])

    # Normal
    nor_p = _find_tex_file(tex_name, "nor_gl")
    if nor_p:
        tex_n = nt.nodes.new("ShaderNodeTexImage")
        tex_n.image = _load_image(nor_p, 'Non-Color')
        tex_n.location = (-440, -540)
        nt.links.new(mapping.outputs["Vector"], tex_n.inputs["Vector"])
        nmap = nt.nodes.new("ShaderNodeNormalMap")
        nmap.location = (-120, -540)
        nmap.inputs["Strength"].default_value = normal_strength
        nt.links.new(tex_n.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

    return mat

def make_image_mat(name, img_path, rough=0.35, metallic=0.1, alpha=False, uv_scale=(1.0, 1.0)):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metallic
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (uv_scale[0], uv_scale[1], 1.0)
    nt.links.new(tc.outputs["UV"], mp.inputs["Vector"])

    ti = nt.nodes.new("ShaderNodeTexImage")
    ti.image = _load_image(img_path, 'sRGB')
    nt.links.new(mp.outputs["Vector"], ti.inputs["Vector"])
    nt.links.new(ti.outputs["Color"], bsdf.inputs["Base Color"])
    if alpha:
        nt.links.new(ti.outputs["Alpha"], bsdf.inputs["Alpha"])
        mat.blend_method = 'CLIP'
        mat.shadow_method = 'CLIP'
    return mat

def make_simple_mat(name, color, rough=0.4, metallic=0.0, emission=None, emission_strength=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metallic
    if emission is not None and emission_strength > 0:
        bsdf.inputs["Emission"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat

def build_materials(gen_paths):
    m = {}
    # Ground & Civil
    m["asphalt"] = make_pbr_mat("Mat_Asphalt", "asphalt_02", uv_scale=(24, 24),
                                hsv_val=0.45, hsv_sat=0.75, rough_mul=0.85, rough_add=0.12, normal_strength=0.65)
    m["concrete"] = make_pbr_mat("Mat_Concrete", "brushed_concrete", uv_scale=(4, 4),
                                 hsv_val=0.82, hsv_sat=0.85, rough_mul=0.9, rough_add=0.08, normal_strength=0.55)
    m["concrete_dark"] = make_pbr_mat("Mat_ConcreteDark", "brushed_concrete", uv_scale=(3, 3),
                                      hsv_val=0.35, hsv_sat=0.7, rough_mul=0.9, rough_add=0.1, normal_strength=0.6)
    m["gravel"] = make_pbr_mat("Mat_Gravel", "gravel_concrete", uv_scale=(14, 14),
                               hsv_val=0.75, hsv_sat=0.8, rough_mul=0.95, rough_add=0.05, normal_strength=0.8)
    m["red_earth"] = make_pbr_mat("Mat_RedEarth", "red_laterite_soil_stones", uv_scale=(26, 26),
                                  hsv_val=0.85, hsv_sat=1.12, rough_mul=0.95, rough_add=0.05, normal_strength=0.85)

    # Industrial Metals & Painted Steel (using 2K metal_plate normal & roughness for real micro-texture!)
    m["galv_steel"] = make_pbr_mat("Mat_GalvSteel", "metal_plate", uv_scale=(3, 3),
                                   tint=(0.66, 0.69, 0.72), tint_fac=0.55,
                                   rough_mul=0.55, rough_add=0.22, metallic_override=0.82, normal_strength=0.35)
    m["chrome_steel"] = make_pbr_mat("Mat_ChromeSteel", "metal_plate", uv_scale=(2, 2),
                                     tint=(0.82, 0.84, 0.86), tint_fac=0.75,
                                     rough_mul=0.25, rough_add=0.10, metallic_override=0.95, normal_strength=0.15)
    m["rust_steel"] = make_pbr_mat("Mat_RustSteel", "rusty_metal", uv_scale=(2, 2),
                                   hsv_val=0.78, rough_mul=0.8, rough_add=0.15, metallic_override=0.45, normal_strength=0.65)
    m["gantry_blue"] = make_pbr_mat("Mat_GantryBlue", "metal_plate", uv_scale=(2, 2),
                                    tint=(0.14, 0.24, 0.36), tint_fac=0.82,
                                    rough_mul=0.5, rough_add=0.28, metallic_override=0.35, normal_strength=0.3)
    m["shed_corrugated"] = make_pbr_mat("Mat_ShedCorrugated", "corrugated_iron", uv_scale=(4, 2),
                                        tint=(0.24, 0.34, 0.44), tint_fac=0.68,
                                        rough_mul=0.55, rough_add=0.24, metallic_override=0.55, normal_strength=0.75)
    m["roof_corrugated"] = make_pbr_mat("Mat_RoofCorrugated", "corrugated_iron", uv_scale=(6, 4),
                                        tint=(0.56, 0.60, 0.64), tint_fac=0.58,
                                        rough_mul=0.55, rough_add=0.25, metallic_override=0.65, normal_strength=0.7)

    # Storage Tank & Tanker Trailer Painted Finishes
    m["tank_white"] = make_pbr_mat("Mat_TankWhite", "metal_plate", uv_scale=(4, 3),
                                   tint=(0.90, 0.91, 0.90), tint_fac=0.88,
                                   rough_mul=0.35, rough_add=0.25, metallic_override=0.12, normal_strength=0.18)
    m["tanker_white"] = make_pbr_mat("Mat_TankerWhite", "metal_plate", uv_scale=(2, 2),
                                     tint=(0.94, 0.94, 0.93), tint_fac=0.92,
                                     rough_mul=0.25, rough_add=0.16, metallic_override=0.15, normal_strength=0.10)
    m["tanker_red"] = make_pbr_mat("Mat_TankerRed", "metal_plate", uv_scale=(2, 2),
                                   tint=(0.76, 0.11, 0.06), tint_fac=0.90,
                                   rough_mul=0.25, rough_add=0.16, metallic_override=0.18, normal_strength=0.10)
    m["tanker_orange"] = make_pbr_mat("Mat_TankerOrange", "metal_plate", uv_scale=(2, 2),
                                      tint=(0.82, 0.14, 0.04), tint_fac=0.94,
                                      rough_mul=0.25, rough_add=0.17, metallic_override=0.16, normal_strength=0.10)
    m["safety_red"] = make_pbr_mat("Mat_SafetyRed", "metal_plate", uv_scale=(2, 2),
                                   tint=(0.74, 0.08, 0.06), tint_fac=0.90,
                                   rough_mul=0.35, rough_add=0.24, metallic_override=0.20, normal_strength=0.2)
    m["safety_yellow"] = make_pbr_mat("Mat_SafetyYellow", "metal_plate", uv_scale=(2, 2),
                                      tint=(0.88, 0.66, 0.04), tint_fac=0.92,
                                      rough_mul=0.35, rough_add=0.24, metallic_override=0.15, normal_strength=0.2)
    m["chassis_dark"] = make_pbr_mat("Mat_ChassisDark", "metal_plate", uv_scale=(2, 2),
                                     tint=(0.07, 0.075, 0.085), tint_fac=0.88,
                                     rough_mul=0.5, rough_add=0.32, metallic_override=0.55, normal_strength=0.3)

    # Rubber, Hoses, Paint Lines, Lights, Glass
    m["rubber"] = make_simple_mat("Mat_Rubber", (0.045, 0.045, 0.048), rough=0.78, metallic=0.0)
    m["hose_black"] = make_simple_mat("Mat_HoseBlack", (0.035, 0.038, 0.042), rough=0.45, metallic=0.05)
    m["paint_yellow"] = make_simple_mat("Mat_PaintYellow", (0.86, 0.64, 0.05), rough=0.65, metallic=0.0)
    m["paint_white"] = make_simple_mat("Mat_PaintWhite", (0.86, 0.86, 0.84), rough=0.68, metallic=0.0)
    m["glass_dark"] = make_simple_mat("Mat_GlassDark", (0.08, 0.14, 0.18), rough=0.08, metallic=0.2)
    m["tail_red"] = make_simple_mat("Mat_TailRed", (0.78, 0.05, 0.03), rough=0.16, metallic=0.15)
    m["tail_amber"] = make_simple_mat("Mat_TailAmber", (0.88, 0.45, 0.02), rough=0.18, metallic=0.1)
    m["flood_lens"] = make_simple_mat("Mat_FloodLens", (0.88, 0.92, 0.96), rough=0.08, metallic=0.35)

    # Signage & Chain-Link Alpha
    m["bay2_sign"] = make_image_mat("Mat_Bay2Sign", gen_paths["bay2_sign"], rough=0.32, metallic=0.1)
    m["control_sign"] = make_image_mat("Mat_ControlSign", gen_paths["control_sign"], rough=0.35, metallic=0.1)
    m["hazard_chevron"] = make_image_mat("Mat_HazardChevron", gen_paths["hazard_chevron"], rough=0.25, metallic=0.15)
    m["yellow_black"] = make_image_mat("Mat_YellowBlack", gen_paths["yellow_black_stripe"], rough=0.35, metallic=0.1)
    m["chainlink"] = make_image_mat("Mat_Chainlink", gen_paths["chainlink_mesh"],
                                    rough=0.35, metallic=0.75, alpha=True, uv_scale=(4.0, 2.5))
    return m


# ---------------------------------------------------------------------------
# 4. GEOMETRY HELPERS (SMOOTH SHADING, BOX UV, PIPES, ELBOWS, TRUSSES)
# ---------------------------------------------------------------------------
def get_collection(name):
    if name in bpy.data.collections:
        return bpy.data.collections[name]
    col = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(col)
    return col

def link_obj(obj, col):
    for c in list(obj.users_collection):
        c.objects.unlink(obj)
    col.objects.link(obj)
    return obj

def apply_box_uv(mesh, scale=1.0):
    bm = bmesh.new()
    bm.from_mesh(mesh)
    uv_layer = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for l in f.loops:
            co = l.vert.co
            if az >= ax and az >= ay:
                u, v = co.x * scale, co.y * scale
            elif ax >= ay and ax >= az:
                u, v = co.y * scale, co.z * scale
            else:
                u, v = co.x * scale, co.z * scale
            l[uv_layer].uv = (u, v)
    bm.to_mesh(mesh)
    bm.free()

def set_smooth(obj, angle_deg=38.0):
    mesh = obj.data
    mesh.polygons.foreach_set('use_smooth', [True] * len(mesh.polygons))
    mesh.use_auto_smooth = True
    mesh.auto_smooth_angle = math.radians(angle_deg)

def add_box(name, size, loc, rot=(0, 0, 0), mat=None, col=None, uv_scale=0.5, bevel=0.0):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=2, affect='EDGES', clamp_overlap=True)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    apply_box_uv(mesh, uv_scale)
    obj = bpy.data.objects.new(name, mesh)
    obj.location = loc
    obj.rotation_euler = rot
    if mat:
        obj.data.materials.append(mat)
    if bevel > 0.0:
        set_smooth(obj, 35.0)
    return link_obj(obj, col or bpy.context.scene.collection)

def add_cyl(name, radius, depth, loc, rot=(0, 0, 0), segs=32, mat=None, col=None,
            uv_scale=0.5, r2=None, smooth=True):
    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm, cap_ends=True, cap_tris=False, segments=segs,
        radius1=radius, radius2=r2 if r2 is not None else radius, depth=depth
    )
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    apply_box_uv(mesh, uv_scale)
    obj = bpy.data.objects.new(name, mesh)
    obj.location = loc
    obj.rotation_euler = rot
    if mat:
        obj.data.materials.append(mat)
    if smooth:
        set_smooth(obj, 42.0)
    return link_obj(obj, col or bpy.context.scene.collection)

def add_strut(name, p1, p2, radius, mat, col, segs=10):
    v1, v2 = Vector(p1), Vector(p2)
    diff = v2 - v1
    length = diff.length
    if length < 1e-4:
        return None
    mid = (v1 + v2) * 0.5
    quat = diff.normalized().to_track_quat('Z', 'Y')
    obj = add_cyl(name, radius, length, mid, quat.to_euler(), segs=segs, mat=mat, col=col, uv_scale=1.0)
    return obj

def add_pipe_run(name, points, radius, mat, col, segs=20, bevel_r=0.25, flanges=True, flange_mat=None):
    """Smooth continuous industrial pipe run with curved elbows and bolted flanges."""
    curve_data = bpy.data.curves.new(name + "_crv", type='CURVE')
    curve_data.dimensions = '3D'
    curve_data.bevel_depth = radius
    curve_data.bevel_resolution = max(3, segs // 4)
    curve_data.use_fill_caps = True

    spline = curve_data.splines.new('POLY')
    # Subdivide corners into smooth 90-degree bends
    pts = [Vector(p) for p in points]
    refined = [pts[0]]
    for i in range(1, len(pts) - 1):
        p_prev, p_cur, p_next = pts[i - 1], pts[i], pts[i + 1]
        d1 = p_cur - p_prev
        d2 = p_next - p_cur
        l1, l2 = d1.length, d2.length
        r = min(bevel_r, l1 * 0.35, l2 * 0.35)
        if r > 0.02:
            a = p_cur - d1.normalized() * r
            b = p_cur + d2.normalized() * r
            for t in (0.0, 0.25, 0.5, 0.75, 1.0):
                # Quadratic Bezier corner
                q = (1 - t) ** 2 * a + 2 * (1 - t) * t * p_cur + t ** 2 * b
                refined.append(q)
        else:
            refined.append(p_cur)
    refined.append(pts[-1])

    spline.points.add(len(refined) - 1)
    for idx, pt in enumerate(refined):
        spline.points[idx].co = (pt.x, pt.y, pt.z, 1.0)

    obj = bpy.data.objects.new(name, curve_data)
    obj.data.materials.append(mat)
    link_obj(obj, col)

    # Convert to mesh for clean UV & GLB export
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.convert(target='MESH')
    obj = bpy.context.active_object
    obj.select_set(False)
    apply_box_uv(obj.data, 0.8)
    set_smooth(obj, 45.0)

    # Add bolted flange rings along straight segments
    if flanges:
        fmat = flange_mat or mat
        for i in range(len(pts) - 1):
            seg_vec = pts[i + 1] - pts[i]
            L = seg_vec.length
            if L > 2.2:
                quat = seg_vec.normalized().to_track_quat('Z', 'Y')
                n_fl = max(1, int(L // 4.5))
                for k in range(1, n_fl + 1):
                    pos = pts[i] + seg_vec * (k / (n_fl + 1))
                    add_cyl(f"{name}_fl_{i}_{k}", radius * 1.48, 0.06, pos,
                            quat.to_euler(), segs=18, mat=fmat, col=col)
    return obj

def add_sign_panel(name, width, height, loc, rot, mat, frame_mat, col):
    # Backing steel frame
    add_box(name + "_frame", (width + 0.08, 0.06, height + 0.08), loc, rot, frame_mat, col, bevel=0.01)
    # Front UV-mapped sign plane
    bm = bmesh.new()
    hw, hh = width * 0.5, height * 0.5
    v0 = bm.verts.new((-hw, -0.036, -hh))
    v1 = bm.verts.new((hw, -0.036, -hh))
    v2 = bm.verts.new((hw, -0.036, hh))
    v3 = bm.verts.new((-hw, -0.036, hh))
    f = bm.faces.new((v0, v1, v2, v3))
    uv_layer = bm.loops.layers.uv.verify()
    uvs = [(0, 0), (1, 0), (1, 1), (0, 1)]
    for loop, uv in zip(f.loops, uvs):
        loop[uv_layer].uv = uv
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = loc
    obj.rotation_euler = rot
    obj.data.materials.append(mat)
    return link_obj(obj, col)


# ---------------------------------------------------------------------------
# 5. POLY HAVEN 3D PROP IMPORTER
# ---------------------------------------------------------------------------
_PROP_TEMPLATES = {}

def load_prop_template(mdl_name):
    if mdl_name in _PROP_TEMPLATES:
        return _PROP_TEMPLATES[mdl_name]
    gltf_path = os.path.join(CACHE_DIR, "models", mdl_name, f"{mdl_name}.gltf")
    if not os.path.exists(gltf_path):
        print(f"[WARN] Missing GLTF model: {gltf_path}")
        return []
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=gltf_path)
    after = set(bpy.data.objects)
    new_objs = [o for o in (after - before) if o.type == 'MESH']
    # Remove non-mesh empties while baking world transforms
    for o in list(after - before):
        if o.type == 'MESH':
            mw = o.matrix_world.copy()
            o.parent = None
            o.matrix_world = mw
    for o in list(after - before):
        if o.type != 'MESH':
            bpy.data.objects.remove(o, do_unlink=True)

    # Normalize pivot so bottom center sits at (0, 0, 0)
    if new_objs:
        min_x = min_y = min_z = 1e9
        max_x = max_y = -1e9
        for o in new_objs:
            for v in o.bound_box:
                w = o.matrix_world @ Vector(v)
                min_x = min(min_x, w.x); max_x = max(max_x, w.x)
                min_y = min(min_y, w.y); max_y = max(max_y, w.y)
                min_z = min(min_z, w.z)
        cx, cy = 0.5 * (min_x + max_x), 0.5 * (min_y + max_y)
        for o in new_objs:
            o.location.x -= cx
            o.location.y -= cy
            o.location.z -= min_z
            # Hide template off-scene in a hidden collection
            for c in list(o.users_collection):
                c.objects.unlink(o)
    _PROP_TEMPLATES[mdl_name] = new_objs
    return new_objs

def place_prop(mdl_name, loc, rot_z=0.0, scale=1.0, col=None, tint_foliage=None):
    tpls = load_prop_template(mdl_name)
    placed = []
    rot_m = Matrix.Rotation(rot_z, 4, 'Z')
    scl_m = Matrix.Scale(scale, 4)
    trn_m = Matrix.Translation(Vector(loc))
    xform = trn_m @ rot_m @ scl_m

    for i, tpl in enumerate(tpls):
        dup = tpl.copy()
        dup.data = tpl.data  # share mesh data for efficiency & compact GLB
        dup.name = f"{mdl_name}_{len(bpy.data.objects)}"
        dup.matrix_world = xform @ tpl.matrix_world
        if tint_foliage is not None:
            # Adjust tree foliage to Harare eucalyptus/msasa green (if purple jacaranda blossoms exist)
            for slot in dup.material_slots:
                if slot.material and slot.material.use_nodes:
                    mname = slot.material.name.lower()
                    if any(k in mname for k in ("flower", "petal", "blossom", "leaf", "leaves", "foliage")):
                        nt = slot.material.node_tree
                        bsdf = next((n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED'), None)
                        if bsdf and not slot.material.get("_harare_tinted"):
                            inp = bsdf.inputs["Base Color"]
                            if inp.is_linked:
                                src = inp.links[0].from_socket
                                mix = nt.nodes.new("ShaderNodeMixRGB")
                                mix.blend_type = 'MIX'
                                mix.inputs["Fac"].default_value = 0.62 if "flower" in mname or "blossom" in mname else 0.28
                                mix.inputs["Color2"].default_value = (*tint_foliage, 1.0)
                                nt.links.new(src, mix.inputs["Color1"])
                                nt.links.new(mix.outputs["Color"], inp)
                            else:
                                inp.default_value = (*tint_foliage, 1.0)
                            slot.material["_harare_tinted"] = True
        link_obj(dup, col or bpy.context.scene.collection)
        placed.append(dup)
    return placed


# ---------------------------------------------------------------------------
# 6. SCENE BUILDERS
# ---------------------------------------------------------------------------
def build_ground_and_drainage(mats):
    col = get_collection("01_Ground_and_Drainage")

    # Huge Harare red-earth surrounding ground plane (no visible horizon cutoff!)
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=4, y_segments=4, size=140.0)
    mesh = bpy.data.meshes.new("RedEarth_Verge")
    bm.to_mesh(mesh)
    bm.free()
    apply_box_uv(mesh, 0.04)
    verge = bpy.data.objects.new("RedEarth_Verge", mesh)
    verge.location = (0.0, 12.0, -0.04)
    verge.data.materials.append(mats["red_earth"])
    link_obj(verge, col)

    # Wide dark weathered asphalt forecourt inside depot perimeter
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=2, y_segments=2, size=1.0)
    bmesh.ops.scale(bm, vec=(26.0, 29.0, 1.0), verts=bm.verts)
    mesh = bpy.data.meshes.new("Asphalt_Forecourt")
    bm.to_mesh(mesh)
    bm.free()
    apply_box_uv(mesh, 0.05)
    apron = bpy.data.objects.new("Asphalt_Forecourt", mesh)
    apron.location = (0.5, -1.5, 0.0)
    apron.data.materials.append(mats["asphalt"])
    link_obj(apron, col)

    # Concrete apron curb edging along left & right perimeter
    add_box("Curb_Left", (0.35, 56.0, 0.14), (-24.2, 2.0, 0.06), mat=mats["concrete"], col=col, bevel=0.02)
    add_box("Curb_Right", (0.35, 56.0, 0.14), (25.2, 2.0, 0.06), mat=mats["concrete"], col=col, bevel=0.02)

    # Painted yellow asphalt tanker bay lane markings
    for lx in (-10.2, -3.4, 3.4, 10.2):
        add_box(f"LaneLine_{lx}", (0.14, 13.5, 0.008), (lx, 0.2, 0.004), mat=mats["paint_yellow"], col=col)
    # Stop bar & safety stripes in front of bays
    add_box("StopBar_Front", (20.8, 0.18, 0.008), (0.0, -6.5, 0.004), mat=mats["paint_white"], col=col)

    # PROMINENT LONG DIAGONAL GALVANIZED STEEL SLATTED DRAINAGE TRENCH GRATING
    # Runs diagonally across foreground loading apron from (-19.5, -14.8) to (18.5, -4.6)
    p_start = Vector((-18.5, -15.2, 0.0))
    p_end = Vector((17.5, -6.4, 0.0))
    diff = p_end - p_start
    trench_len = diff.length
    trench_ang = math.atan2(diff.y, diff.x)
    trench_mid = (p_start + p_end) * 0.5
    trench_w = 0.72

    # Dark recessed trench channel bottom (sits slightly above asphalt? No: border curbs raised 2.5cm + recessed dark center)
    add_box("Drain_ChannelBase", (trench_len, trench_w, 0.022),
            (trench_mid.x, trench_mid.y, 0.004), (0, 0, trench_ang), mats["concrete_dark"], col)

    # Concrete border curbs flanking both sides of the diagonal trench
    perp = Vector((-math.sin(trench_ang), math.cos(trench_ang), 0.0))
    for side in (-1, 1):
        c_pos = trench_mid + perp * (side * (trench_w * 0.5 + 0.12))
        add_box(f"Drain_Curb_{side}", (trench_len + 0.2, 0.22, 0.048),
                (c_pos.x, c_pos.y, 0.018), (0, 0, trench_ang), mats["concrete"], col, bevel=0.008)
        # Galvanized steel angle-iron edge rails
        r_pos = trench_mid + perp * (side * (trench_w * 0.5 - 0.025))
        add_box(f"Drain_Rail_{side}", (trench_len, 0.05, 0.036),
                (r_pos.x, r_pos.y, 0.024), (0, 0, trench_ang), mats["galv_steel"], col)

    # Center longitudinal bearing bars
    for frac in (-0.22, 0.0, 0.22):
        b_pos = trench_mid + perp * (frac * trench_w)
        add_box(f"Drain_Bar_{frac:.2f}", (trench_len, 0.018, 0.024),
                (b_pos.x, b_pos.y, 0.020), (0, 0, trench_ang), mats["galv_steel"], col)

    # Build all transverse galvanized steel grating slats into ONE merged high-detail mesh (fast & clean!)
    bm_slats = bmesh.new()
    slat_spacing = 0.095
    n_slats = int(trench_len / slat_spacing)
    rot_m = Matrix.Rotation(trench_ang, 4, 'Z')
    dir_v = diff.normalized()
    for i in range(n_slats):
        dist = (i + 0.5) * slat_spacing
        pos = p_start + dir_v * dist + Vector((0, 0, 0.028))
        ret = bmesh.ops.create_cube(bm_slats, size=1.0)
        verts = ret["verts"]
        bmesh.ops.scale(bm_slats, vec=(0.038, trench_w - 0.04, 0.026), verts=verts)
        bmesh.ops.transform(bm_slats, matrix=Matrix.Translation(pos) @ rot_m, verts=verts)
    mesh_slats = bpy.data.meshes.new("Drain_GalvSlats")
    bm_slats.to_mesh(mesh_slats)
    bm_slats.free()
    apply_box_uv(mesh_slats, 1.5)
    obj_slats = bpy.data.objects.new("Drain_GalvSlats", mesh_slats)
    obj_slats.data.materials.append(mats["galv_steel"])
    link_obj(obj_slats, col)


def build_fuel_tanker_trailer(name, center_xy, yaw, barrel_mat, stripe_mat, mats, col):
    """Build a detailed cylindrical bulk fuel tanker semi-trailer parked at Bay 2."""
    parent = bpy.data.objects.new(name, None)
    parent.location = (center_xy[0], center_xy[1], 0.0)
    parent.rotation_euler = (0.0, 0.0, yaw)
    link_obj(parent, col)

    def _p(obj):
        if obj is not None:
            obj.parent = parent
        return obj

    # Tanker runs along local Y axis: rear at Y = -5.2, front at Y = +5.2
    tank_len = 9.8
    tank_r = 1.16
    tank_cz = 2.48  # center height of cylindrical barrel

    # 1. Main cylindrical barrel (smooth 48-seg cylinder)
    _p(add_cyl(f"{name}_Barrel", tank_r, tank_len, (0, 0, tank_cz),
               (math.pi * 0.5, 0, 0), segs=48, mat=barrel_mat, col=col, uv_scale=0.35))

    # 2. Domed elliptical end-caps (rear & front)
    for side, sy in (("Rear", -tank_len * 0.5), ("Front", tank_len * 0.5)):
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=48, v_segments=20, radius=tank_r)
        bmesh.ops.scale(bm, vec=(1.0, 0.42, 1.0), verts=bm.verts)
        mesh = bpy.data.meshes.new(f"{name}_Dome_{side}")
        bm.to_mesh(mesh)
        bm.free()
        apply_box_uv(mesh, 0.4)
        dome = bpy.data.objects.new(f"{name}_Dome_{side}", mesh)
        dome.location = (0, sy, tank_cz)
        dome.data.materials.append(barrel_mat)
        set_smooth(dome, 45.0)
        link_obj(dome, col)
        _p(dome)

    # 3. Bold horizontal safety stripe band around the barrel & stiffening weld rings
    _p(add_cyl(f"{name}_StripeBand", tank_r + 0.012, tank_len * 0.94, (0, 0, tank_cz - 0.12),
               (math.pi * 0.5, 0, 0), segs=48, mat=stripe_mat, col=col, uv_scale=0.4))
    # Mask top half of stripe band? Actually make 3 circumferential colored/chrome stiffening bands!
    # Wait: a full cylinder around the barrel covers the whole barrel! Instead make 3 crisp circumferential bands
    # and longitudinal side hazard stripes on left & right flanks!
    bpy.data.objects.remove(bpy.data.objects[f"{name}_StripeBand"], do_unlink=True)

    # Circumferential tank compartment weld rings + rear/front accent collars
    for ry in (-4.4, -2.2, 0.0, 2.2, 4.4):
        _p(add_cyl(f"{name}_Ring_{ry:.1f}", tank_r + 0.022, 0.07, (0, ry, tank_cz),
                   (math.pi * 0.5, 0, 0), segs=48, mat=mats["chrome_steel"], col=col))
    # Rear & front colored hazard collar bands around barrel
    for cy, bw in ((-3.9, 0.65), (3.9, 0.65)):
        _p(add_cyl(f"{name}_Band_{cy:.1f}", tank_r + 0.014, bw, (0, cy, tank_cz),
                   (math.pi * 0.5, 0, 0), segs=48, mat=stripe_mat, col=col))

    # Seamless curved cylindrical side stripe arcs hugging the barrel flanks
    bm_st = bmesh.new()
    arc_r = tank_r + 0.008
    half_l = tank_len * 0.44
    for base_ang in (0.0, math.pi):
        angs = [base_ang + math.radians(a) for a in (-16, -8, 0, 8, 16)]
        ring_f = [bm_st.verts.new((arc_r * math.cos(a), -half_l, tank_cz + arc_r * math.sin(a))) for a in angs]
        ring_b = [bm_st.verts.new((arc_r * math.cos(a),  half_l, tank_cz + arc_r * math.sin(a))) for a in angs]
        for k in range(len(angs) - 1):
            bm_st.faces.new((ring_f[k], ring_f[k+1], ring_b[k+1], ring_b[k]))
    mesh_st = bpy.data.meshes.new(f"{name}_CurvedStripe")
    bm_st.to_mesh(mesh_st); bm_st.free(); apply_box_uv(mesh_st, 0.4)
    obj_st = bpy.data.objects.new(f"{name}_CurvedStripe", mesh_st)
    obj_st.data.materials.append(stripe_mat)
    set_smooth(obj_st, 45.0)
    link_obj(obj_st, col)
    _p(obj_st)

    # 4. Top manway inspection hatches (4 domed bolted hatches along spine)
    for hy in (-3.2, -1.1, 1.1, 3.2):
        _p(add_cyl(f"{name}_Manway_{hy:.1f}", 0.28, 0.22, (0, hy, tank_cz + tank_r + 0.05),
                   (0, 0, 0), segs=24, mat=mats["chrome_steel"], col=col))
        _p(add_cyl(f"{name}_ManwayLid_{hy:.1f}", 0.31, 0.05, (0, hy, tank_cz + tank_r + 0.17),
                   (0, 0, 0), segs=24, mat=mats["galv_steel"], col=col))

    # 5. Top spill-box coaming, perforated galvanized catwalk & folding safety handrails
    cat_z = tank_cz + tank_r + 0.08
    for sx in (-0.48, 0.48):
        _p(add_box(f"{name}_Coaming_{sx:.2f}", (0.04, tank_len * 0.92, 0.22),
                   (sx, 0, cat_z + 0.05), mat=mats["galv_steel"], col=col))
    # Catwalk deck beside manways
    _p(add_box(f"{name}_Catwalk", (0.42, tank_len * 0.90, 0.03),
               (-0.24, 0, cat_z + 0.04), mat=mats["galv_steel"], col=col))
    # Top tubular safety handrails (both sides)
    rail_h = 0.88
    for sx in (-0.54, 0.54):
        _p(add_cyl(f"{name}_TopRailHi_{sx:.2f}", 0.022, tank_len * 0.90, (sx, 0, cat_z + rail_h),
                   (math.pi * 0.5, 0, 0), segs=12, mat=mats["galv_steel"], col=col))
        _p(add_cyl(f"{name}_TopRailMid_{sx:.2f}", 0.018, tank_len * 0.90, (sx, 0, cat_z + rail_h * 0.52),
                   (math.pi * 0.5, 0, 0), segs=12, mat=mats["galv_steel"], col=col))
        for py in (-4.3, -2.2, 0.0, 2.2, 4.3):
            _p(add_cyl(f"{name}_TopPost_{sx:.2f}_{py:.1f}", 0.022, rail_h, (sx, py, cat_z + rail_h * 0.5),
                       (0, 0, 0), segs=10, mat=mats["galv_steel"], col=col))

    # 6. Rear steel safety ladder climbing rear dome from bumper to top catwalk
    lad_y = -tank_len * 0.5 - 0.52
    for lx in (-0.22, 0.22):
        _p(add_cyl(f"{name}_LadRail_{lx:.2f}", 0.024, 2.85, (lx, lad_y, 2.28),
                   (0, 0, 0), segs=12, mat=mats["galv_steel"], col=col))
        # Stand-off brackets into rear dome
        for bz in (1.25, 2.35, 3.35):
            _p(add_strut(f"{name}_LadBrk_{lx:.2f}_{bz:.2f}", (lx, lad_y, bz), (lx, lad_y + 0.34, bz),
                         0.018, mats["galv_steel"], col))
    for r_idx in range(11):
        rz = 0.96 + r_idx * 0.26
        _p(add_cyl(f"{name}_LadRung_{r_idx}", 0.015, 0.44, (0, lad_y, rz),
                   (0, math.pi * 0.5, 0), segs=10, mat=mats["galv_steel"], col=col))

    # 7. Heavy Steel Chassis Frame, Tank Saddles & Underside API Bottom-Loading Manifold
    for sx in (-0.52, 0.52):
        _p(add_box(f"{name}_ChassisBeam_{sx:.2f}", (0.14, tank_len + 0.6, 0.28),
                   (sx, -0.1, 1.18), mat=mats["chassis_dark"], col=col, bevel=0.01))
    # Cradle saddles supporting barrel
    for sy in (-4.0, -1.5, 1.5, 4.0):
        _p(add_box(f"{name}_Saddle_{sy:.1f}", (1.35, 0.22, 0.36),
                   (0, sy, 1.38), mat=mats["chassis_dark"], col=col, bevel=0.01))

    # Side API bottom-loading discharge valve box + 4 chrome couplers + hose storage tube
    _p(add_box(f"{name}_ValveBox", (0.45, 1.75, 0.52), (-0.88, -0.35, 0.96),
               mat=mats["galv_steel"], col=col, bevel=0.015))
    for vy in (-0.95, -0.55, -0.15, 0.25):
        _p(add_cyl(f"{name}_APIValve_{vy:.2f}", 0.065, 0.26, (-1.12, vy, 0.92),
                   (0, math.pi * 0.5, 0), segs=16, mat=mats["chrome_steel"], col=col))
        _p(add_cyl(f"{name}_APICap_{vy:.2f}", 0.08, 0.05, (-1.24, vy, 0.92),
                   (0, math.pi * 0.5, 0), segs=16, mat=mats["safety_red"], col=col))
    # Long cylindrical fuel hose carrier tube mounted along chassis side
    _p(add_cyl(f"{name}_HoseTube", 0.11, 5.2, (0.98, 0.2, 1.05),
               (math.pi * 0.5, 0, 0), segs=18, mat=mats["chrome_steel"], col=col))

    # 8. Rear Reflective Hazard Chevron Bumper, Underrun Bar & Tail Lights
    rear_y = -tank_len * 0.5 - 0.38
    _p(add_box(f"{name}_RearBumper", (2.38, 0.16, 0.32), (0, rear_y, 0.72),
               mat=mats["chassis_dark"], col=col, bevel=0.015))
    _p(add_sign_panel(f"{name}_Chevron", 2.26, 0.24, (0, rear_y - 0.06, 0.72),
                      (0, 0, 0), mats["hazard_chevron"], mats["chassis_dark"], col))
    # Rear brake & turn indicator lights
    for sx in (-0.96, 0.96):
        _p(add_box(f"{name}_TailRed_{sx:.2f}", (0.18, 0.06, 0.12), (sx, rear_y - 0.09, 0.96),
                   mat=mats["tail_red"], col=col))
        _p(add_box(f"{name}_TailAmb_{sx:.2f}", (0.12, 0.06, 0.12), (sx * 0.80, rear_y - 0.09, 0.96),
                   mat=mats["tail_amber"], col=col))

    # 9. Tri-Axle Dual-Wheel Assemblies (12 tires solidly resting at Z = 0.0!)
    wheel_r = 0.52
    tire_w = 0.28
    for ay in (-3.85, -2.55, -1.25):
        # Solid steel axle beam
        _p(add_cyl(f"{name}_Axle_{ay:.2f}", 0.085, 2.05, (0, ay, wheel_r),
                   (0, math.pi * 0.5, 0), segs=14, mat=mats["chassis_dark"], col=col))
        # Dual wheels on left & right
        for wx in (-1.04, -0.72, 0.72, 1.04):
            _p(add_cyl(f"{name}_Tire_{ay:.2f}_{wx:.2f}", wheel_r, tire_w, (wx, ay, wheel_r),
                       (0, math.pi * 0.5, 0), segs=28, mat=mats["rubber"], col=col))
            _p(add_cyl(f"{name}_Rim_{ay:.2f}_{wx:.2f}", wheel_r * 0.56, tire_w + 0.02, (wx, ay, wheel_r),
                       (0, math.pi * 0.5, 0), segs=20, mat=mats["chrome_steel"], col=col))
            _p(add_cyl(f"{name}_Hub_{ay:.2f}_{wx:.2f}", wheel_r * 0.22, tire_w + 0.06, (wx, ay, wheel_r),
                       (0, math.pi * 0.5, 0), segs=14, mat=mats["chassis_dark"], col=col))
    # Mudguards / fenders over tri-axle bogie
    for sx in (-0.90, 0.90):
        _p(add_box(f"{name}_Mudguard_{sx:.2f}", (0.64, 3.95, 0.06), (sx, -2.55, wheel_r * 2.0 + 0.10),
                   mat=mats["chassis_dark"], col=col, bevel=0.015))
        _p(add_box(f"{name}_Mudflap_{sx:.2f}", (0.58, 0.03, 0.62), (sx, -4.52, 0.42),
                   mat=mats["rubber"], col=col))

    # 10. Front Landing Gear Legs (firmly planted on asphalt Z = 0.0!)
    for sx in (-0.68, 0.68):
        _p(add_box(f"{name}_GearLeg_{sx:.2f}", (0.14, 0.14, 1.06), (sx, 2.85, 0.55),
                   mat=mats["chassis_dark"], col=col))
        _p(add_box(f"{name}_GearFoot_{sx:.2f}", (0.30, 0.34, 0.06), (sx, 2.85, 0.03),
                   mat=mats["galv_steel"], col=col, bevel=0.01))
    _p(add_strut(f"{name}_GearCross", (-0.68, 2.85, 0.48), (0.68, 2.85, 0.48), 0.03, mats["chassis_dark"], col))

    # 11. Front fifth-wheel kingpin plate
    _p(add_box(f"{name}_KingpinPlate", (1.2, 0.9, 0.08), (0, 4.4, 1.06), mat=mats["chassis_dark"], col=col))
    return parent


def build_bay2_gantry(mats):
    col = get_collection("02_Bay2_Loading_Gantry")

    # Canopy spans X in [-11.8, +11.8], Y in [-1.8, +4.4], Roof at Z = 6.25m
    col_xs = (-10.6, -3.55, 3.55, 10.6)
    col_ys = (-1.2, 3.8)
    canopy_h = 6.25

    # Structural H-columns on chamfered concrete plinths with yellow/black hazard base wraps
    for cx in col_xs:
        for cy in col_ys:
            add_box(f"Bay2_Plinth_{cx}_{cy}", (0.68, 0.68, 0.42), (cx, cy, 0.21),
                    mat=mats["concrete"], col=col, bevel=0.03)
            add_box(f"Bay2_ColBase_{cx}_{cy}", (0.32, 0.32, 1.25), (cx, cy, 1.02),
                    mat=mats["yellow_black"], col=col)
            add_box(f"Bay2_Col_{cx}_{cy}", (0.28, 0.28, canopy_h - 1.5), (cx, cy, 1.65 + (canopy_h - 1.5) * 0.5),
                    mat=mats["gantry_blue"], col=col, bevel=0.01)

    # Overhead structural steel beams & fascia
    for cy in col_ys:
        add_box(f"Bay2_MainBeam_{cy}", (23.4, 0.34, 0.58), (0.0, cy, canopy_h),
                mat=mats["gantry_blue"], col=col, bevel=0.015)
    for cx in col_xs:
        add_box(f"Bay2_CrossBeam_{cx}", (0.26, 6.4, 0.44), (cx, 1.3, canopy_h - 0.05),
                mat=mats["gantry_blue"], col=col)
    # Corrugated steel canopy roof deck (slight drainage pitch)
    add_box("Bay2_RoofDeck", (24.2, 7.2, 0.12), (0.0, 1.3, canopy_h + 0.36),
            (math.radians(2.0), 0, 0), mat=mats["roof_corrugated"], col=col)
    # Front fascia skirt
    add_box("Bay2_FasciaFront", (24.2, 0.08, 0.72), (0.0, -2.25, canopy_h + 0.08),
            mat=mats["gantry_blue"], col=col)

    # Crisp BAY 2 Signage Board mounted prominently on front fascia
    add_sign_panel("Bay2_HeroSign", 6.2, 1.55, (0.0, -2.33, canopy_h + 0.08),
                   (0, 0, 0), mats["bay2_sign"], mats["chassis_dark"], col)

    # Under-canopy overhead industrial bay light fixtures
    for lx in (-7.0, 0.0, 7.0):
        add_box(f"Bay2_LightBox_{lx}", (1.3, 0.28, 0.09), (lx, 1.2, canopy_h - 0.28),
                mat=mats["galv_steel"], col=col)
        add_box(f"Bay2_LightLens_{lx}", (1.22, 0.22, 0.03), (lx, 1.2, canopy_h - 0.33),
                mat=mats["flood_lens"], col=col)

    # Two raised concrete loading islands between the 3 tanker bays (X = -3.55 and X = +3.55)
    for ix in (-3.55, 3.55):
        add_box(f"Island_Slab_{ix}", (1.65, 8.6, 0.24), (ix, 1.2, 0.12),
                mat=mats["concrete"], col=col, bevel=0.03)
        # Elevated steel loading platform deck & safety yellow handrails
        plat_z = 2.65
        add_box(f"Island_Plat_{ix}", (1.32, 5.2, 0.08), (ix, 1.2, plat_z),
                mat=mats["galv_steel"], col=col)
        for sx in (-0.60, 0.60):
            add_cyl(f"Island_RailHi_{ix}_{sx}", 0.024, 5.2, (ix + sx, 1.2, plat_z + 1.05),
                    (math.pi * 0.5, 0, 0), segs=10, mat=mats["safety_yellow"], col=col)
            add_cyl(f"Island_RailMid_{ix}_{sx}", 0.020, 5.2, (ix + sx, 1.2, plat_z + 0.55),
                    (math.pi * 0.5, 0, 0), segs=10, mat=mats["safety_yellow"], col=col)
            for py in (-1.3, 0.0, 1.3, 2.5, 3.7):
                add_cyl(f"Island_Post_{ix}_{sx}_{py}", 0.024, 1.05, (ix + sx, py, plat_z + 0.52),
                        (0, 0, 0), segs=10, mat=mats["safety_yellow"], col=col)
        # Access steel stairs at north end of island
        for s in range(9):
            add_box(f"Island_Step_{ix}_{s}", (0.75, 0.26, 0.04),
                    (ix, 4.0 + s * 0.24, 0.32 + s * 0.26), mat=mats["galv_steel"], col=col)

        # Metering & pump skid cabinets on concrete island
        for my in (-0.4, 1.6):
            add_box(f"MeterBox_{ix}_{my}", (0.62, 0.55, 1.25), (ix, my, 0.85),
                    mat=mats["gantry_blue"], col=col, bevel=0.02)
            add_box(f"MeterDial_{ix}_{my}", (0.38, 0.04, 0.34), (ix, my - 0.29, 1.22),
                    mat=mats["tank_white"], col=col)

        # Yellow/black safety bollards protecting front & rear ends of each island
        for by in (-3.35, -2.95, 5.65):
            for bx_off in (-0.52, 0.52):
                add_cyl(f"Bollard_{ix}_{by}_{bx_off}", 0.095, 1.12, (ix + bx_off, by, 0.56),
                        (0, 0, 0), segs=18, mat=mats["yellow_black"], col=col)
                add_cyl(f"BollardCap_{ix}_{by}_{bx_off}", 0.10, 0.05, (ix + bx_off, by, 1.13),
                        (0, 0, 0), segs=18, mat=mats["safety_yellow"], col=col)

        # Overhead articulated steel loading gantry arms + curved black flexible fuel hoses
        # Extending left & right toward the parked tanker trailers!
        for arm_side in (-1, 1):
            for ay in (0.1, 2.2):
                # Vertical riser pipe from island up to gantry overhead swivel
                p0 = (ix + arm_side * 0.35, ay, 0.24)
                p1 = (ix + arm_side * 0.35, ay, 4.55)
                p2 = (ix + arm_side * 1.45, ay - 0.15, 4.55)
                p3 = (ix + arm_side * 2.15, ay - 0.35, 3.75)
                p_mat = mats["safety_red"] if ay < 1.0 else mats["safety_yellow"]
                add_pipe_run(f"LoadArm_{ix}_{arm_side}_{ay}", [p0, p1, p2, p3],
                             0.075, p_mat, col, segs=14, bevel_r=0.22, flanges=False)
                # Counterweight balance cylinder on swivel elbow
                add_cyl(f"LoadArmCW_{ix}_{arm_side}_{ay}", 0.13, 0.32,
                        (ix + arm_side * 0.15, ay, 4.72), (0, math.pi * 0.5, 0),
                        segs=16, mat=mats["chassis_dark"], col=col)
                # Curved black flexible fuel hose draping gracefully down toward tanker side/top
                h0 = Vector(p3)
                h1 = Vector((ix + arm_side * 2.35, ay - 0.45, 2.55))
                h2 = Vector((ix + arm_side * 2.20, ay - 0.55, 1.65))
                h3 = Vector((ix + arm_side * 2.48, ay - 0.65, 1.15))
                add_pipe_run(f"FlexHose_{ix}_{arm_side}_{ay}", [h0, h1, h2, h3],
                             0.045, mats["hose_black"], col, segs=12, bevel_r=0.35, flanges=False)

    # Outer bollards protecting outer canopy columns
    for cx in (-10.6, 10.6):
        for bx_off in (-0.55, 0.55):
            add_cyl(f"OuterBollard_{cx}_{bx_off}", 0.095, 1.08, (cx + bx_off, -2.05, 0.54),
                    (0, 0, 0), segs=18, mat=mats["yellow_black"], col=col)

    # Park the ROW OF 3 DETAILED CYLINDRICAL BULK FUEL TANKER TRAILERS side-by-side in Bay 2!
    t_col = get_collection("03_Fuel_Tanker_Trailers")
    # Left tanker: gleaming white with bright red safety bands
    build_fuel_tanker_trailer("Tanker_Bay2_Left", (-7.1, 0.3), math.radians(1.5),
                              mats["tanker_white"], mats["tanker_red"], mats, t_col)
    # Center tanker: bright red/orange barrel with white safety bands
    build_fuel_tanker_trailer("Tanker_Bay2_Center", (0.0, -0.4), math.radians(-1.0),
                              mats["tanker_orange"], mats["tanker_white"], mats, t_col)
    # Right tanker: gleaming white barrel with bright orange/red safety bands
    build_fuel_tanker_trailer("Tanker_Bay2_Right", (7.1, 0.6), math.radians(0.8),
                              mats["tanker_white"], mats["tanker_orange"], mats, t_col)


def build_storage_tanks_and_bund(mats):
    col = get_collection("04_Bulk_Storage_Tanks_and_Bund")

    # 1. Concrete Containment Bund enclosing X in [-22.5, 24.5], Y in [10.0, 29.5]
    bund_h = 2.05
    bund_t = 0.45
    # Gravel floor inside bund
    add_box("Bund_GravelFloor", (46.8, 19.3, 0.14), (1.0, 19.75, 0.05), mat=mats["gravel"], col=col, uv_scale=0.18)

    # Four perimeter concrete bund walls
    add_box("Bund_FrontWall", (47.4, bund_t, bund_h), (1.0, 10.0, bund_h * 0.5),
            mat=mats["concrete"], col=col, bevel=0.02)
    add_box("Bund_BackWall", (47.4, bund_t, bund_h), (1.0, 29.5, bund_h * 0.5),
            mat=mats["concrete"], col=col, bevel=0.02)
    add_box("Bund_LeftWall", (bund_t, 19.9, bund_h), (-22.5, 19.75, bund_h * 0.5),
            mat=mats["concrete"], col=col, bevel=0.02)
    add_box("Bund_RightWall", (bund_t, 19.9, bund_h), (24.5, 19.75, bund_h * 0.5),
            mat=mats["concrete"], col=col, bevel=0.02)

    # Structural concrete buttress pilasters along front bund wall
    for px in range(-21, 25, 5):
        add_box(f"Bund_Pilaster_{px}", (0.48, 0.68, bund_h + 0.06), (px, 9.88, bund_h * 0.5),
                mat=mats["concrete"], col=col, bevel=0.02)

    # 2. Four Massive White Vertical Cylindrical Bulk Fuel Storage Tanks
    tank_specs = [
        ("Tank_T01", (-14.2, 20.0), 5.1, 11.4),
        ("Tank_T02", (-2.2, 20.0), 5.1, 11.4),
        ("Tank_T03", (9.8, 20.0), 5.1, 11.4),
        ("Tank_T04", (20.2, 22.8), 4.2, 10.6),
    ]

    for tname, (tx, ty), tr, th in tank_specs:
        # Concrete ring foundation
        add_cyl(f"{tname}_Found", tr + 0.35, 0.42, (tx, ty, 0.21), segs=48, mat=mats["concrete"], col=col)
        # Main vertical white steel shell (smooth 64-seg cylinder)
        add_cyl(f"{tname}_Shell", tr, th, (tx, ty, 0.42 + th * 0.5), segs=64, mat=mats["tank_white"], col=col, uv_scale=0.18)

        # RED AND YELLOW HORIZONTAL HAZARD BANDS around upper & lower circumference!
        add_cyl(f"{tname}_BandRedHi", tr + 0.025, 0.68, (tx, ty, 0.42 + th - 1.15),
                segs=64, mat=mats["safety_red"], col=col)
        add_cyl(f"{tname}_BandYelHi", tr + 0.025, 0.42, (tx, ty, 0.42 + th - 1.78),
                segs=64, mat=mats["safety_yellow"], col=col)
        add_cyl(f"{tname}_BandRedLo", tr + 0.025, 0.52, (tx, ty, 2.65),
                segs=64, mat=mats["safety_red"], col=col)

        # Shallow conical roof + central pressure/vacuum breather vent stack
        roof_h = 1.35
        add_cyl(f"{tname}_Roof", tr + 0.12, roof_h, (tx, ty, 0.42 + th + roof_h * 0.5),
                segs=64, r2=0.35, mat=mats["tank_white"], col=col)
        add_cyl(f"{tname}_Vent", 0.38, 0.95, (tx, ty, 0.42 + th + roof_h + 0.35),
                segs=20, mat=mats["galv_steel"], col=col)

        # Red vertical foam-pourer fire suppression riser pipe up front of tank
        add_pipe_run(f"{tname}_FoamRiser", [
            (tx + 0.6, ty - tr - 0.9, 0.4),
            (tx + 0.6, ty - tr - 0.28, 0.4),
            (tx + 0.6, ty - tr - 0.28, 0.42 + th + 0.18),
            (tx + 0.6, ty - tr + 0.35, 0.42 + th + 0.18),
        ], 0.11, mats["safety_red"], col, segs=12, bevel_r=0.18, flanges=True, flange_mat=mats["galv_steel"])

        # TOP PERIMETER SAFETY RAILINGS around roof rim
        rail_r = tr - 0.12
        rail_z0 = 0.42 + th + 0.06
        n_posts = 24
        pts_hi = []
        pts_mid = []
        for k in range(n_posts + 1):
            ang = (k / n_posts) * 2.0 * math.pi
            px = tx + rail_r * math.cos(ang)
            py = ty + rail_r * math.sin(ang)
            pts_hi.append((px, py, rail_z0 + 1.08))
            pts_mid.append((px, py, rail_z0 + 0.55))
            if k < n_posts:
                add_cyl(f"{tname}_RoofPost_{k}", 0.025, 1.12, (px, py, rail_z0 + 0.54),
                        segs=8, mat=mats["galv_steel"], col=col)
        add_pipe_run(f"{tname}_RoofRailHi", pts_hi, 0.025, mats["galv_steel"], col, segs=8, bevel_r=0.05, flanges=False)
        add_pipe_run(f"{tname}_RoofRailMid", pts_mid, 0.020, mats["galv_steel"], col, segs=8, bevel_r=0.05, flanges=False)

        # EXTERNAL STEEL SPIRAL STAIRCASE wrapping around the front-visible side of each tank!
        stair_r_in = tr + 0.06
        stair_r_out = tr + 0.88
        n_steps = 44
        ang_start = -math.pi * 0.88  # starts visible on front-left
        ang_sweep = math.pi * 0.72   # wraps across the front face up to top-right
        bm_stairs = bmesh.new()
        rail_pts_top = []
        rail_pts_mid = []
        for s in range(n_steps):
            frac = s / (n_steps - 1)
            ang = ang_start + frac * ang_sweep
            sz = 0.55 + frac * (th - 0.45)
            rmid = 0.5 * (stair_r_in + stair_r_out)
            sx = tx + rmid * math.cos(ang)
            sy = ty + rmid * math.sin(ang)
            ret = bmesh.ops.create_cube(bm_stairs, size=1.0)
            bmesh.ops.scale(bm_stairs, vec=(stair_r_out - stair_r_in, 0.28, 0.045), verts=ret["verts"])
            bmesh.ops.transform(bm_stairs, matrix=Matrix.Translation((sx, sy, sz)) @ Matrix.Rotation(ang, 4, 'Z'),
                                verts=ret["verts"])
            ox = tx + stair_r_out * math.cos(ang)
            oy = ty + stair_r_out * math.sin(ang)
            rail_pts_top.append((ox, oy, sz + 1.05))
            rail_pts_mid.append((ox, oy, sz + 0.52))
            if s % 4 == 0:
                add_cyl(f"{tname}_StairPost_{s}", 0.024, 1.08, (ox, oy, sz + 0.52),
                        segs=8, mat=mats["galv_steel"], col=col)
        mesh_st = bpy.data.meshes.new(f"{tname}_SpiralStairs")
        bm_stairs.to_mesh(mesh_st)
        bm_stairs.free()
        apply_box_uv(mesh_st, 1.0)
        obj_st = bpy.data.objects.new(f"{tname}_SpiralStairs", mesh_st)
        obj_st.data.materials.append(mats["galv_steel"])
        link_obj(obj_st, col)
        add_pipe_run(f"{tname}_StairRailTop", rail_pts_top, 0.028, mats["safety_yellow"], col, segs=8, bevel_r=0.05, flanges=False)
        add_pipe_run(f"{tname}_StairRailMid", rail_pts_mid, 0.022, mats["galv_steel"], col, segs=8, bevel_r=0.05, flanges=False)

    # Inter-tank elevated steel crossover catwalks between T01-T02 and T02-T03
    for x1, x2 in ((-9.1, -7.3), (2.9, 4.7)):
        mx = 0.5 * (x1 + x2)
        cz = 11.78
        add_box(f"TankBridge_{mx:.1f}", (x2 - x1 + 0.6, 1.05, 0.08), (mx, 20.0, cz), mat=mats["galv_steel"], col=col)
        for sy in (19.52, 20.48):
            add_cyl(f"BridgeRail_{mx:.1f}_{sy:.2f}", 0.025, x2 - x1 + 0.6, (mx, sy, cz + 1.02),
                    (0, math.pi * 0.5, 0), segs=10, mat=mats["safety_yellow"], col=col)

    # 3. INTRICATE SILVER / RED / YELLOW PIPE MANIFOLDS in front of bund & connecting to Bay 2
    # Concrete pipe sleeper beams
    for sx in range(-18, 22, 4):
        add_box(f"PipeSleeper_{sx}", (0.38, 2.2, 0.36), (sx, 11.6, 0.18), mat=mats["concrete"], col=col, bevel=0.02)

    pipe_specs = [
        ("Pipe_Silver_Main1", 11.0, 0.58, 0.16, mats["chrome_steel"]),
        ("Pipe_Red_Main2",    11.45, 0.58, 0.15, mats["safety_red"]),
        ("Pipe_Yellow_Main3", 11.90, 0.58, 0.14, mats["safety_yellow"]),
        ("Pipe_Silver_Main4", 12.35, 0.58, 0.13, mats["galv_steel"]),
    ]
    for pname, py, pz, pr, pmat in pipe_specs:
        add_pipe_run(pname, [(-18.5, py, pz), (20.5, py, pz)], pr, pmat, col, segs=18, flanges=True, flange_mat=mats["galv_steel"])

    # Branch risers & gate valves from manifold into each tank + supply headers out over bund wall toward Bay 2
    for idx, (tname, (tx, ty), tr, th) in enumerate(tank_specs[:3]):
        pmat = [mats["chrome_steel"], mats["safety_red"], mats["safety_yellow"]][idx]
        add_pipe_run(f"Branch_{tname}", [
            (tx - 1.2, 11.0 + idx * 0.45, 0.58),
            (tx - 1.2, 11.0 + idx * 0.45, 1.35),
            (tx - 1.2, ty - tr + 0.1, 1.35),
        ], 0.14, pmat, col, segs=16, bevel_r=0.22, flanges=True, flange_mat=mats["galv_steel"])
        # Gate valve handwheel
        vx, vy, vz = tx - 1.2, 12.8, 1.35
        add_cyl(f"ValveBody_{tname}", 0.22, 0.24, (vx, vy, vz), (math.pi * 0.5, 0, 0), segs=16, mat=mats["safety_red"], col=col)
        add_cyl(f"ValveStem_{tname}", 0.035, 0.48, (vx, vy, vz + 0.30), segs=12, mat=mats["chrome_steel"], col=col)
        # Handwheel ring
        bpy.ops.mesh.primitive_torus_add(major_radius=0.22, minor_radius=0.028, location=(vx, vy, vz + 0.54))
        hw = bpy.context.active_object
        hw.name = f"ValveWheel_{tname}"
        hw.data.materials.append(mats["safety_red"])
        set_smooth(hw, 45.0)
        link_obj(hw, col)

    # Exposed front pump & transfer pipe manifold rack right in front of bund wall (clearly visible!)
    for sx in range(-18, 22, 4):
        add_box(f"FrontPipeSupport_{sx}", (0.28, 1.35, 0.55), (sx, 8.9, 0.275), mat=mats["concrete"], col=col, bevel=0.02)
    front_pipes = [
        ("FrontManifold_Silver1", 8.55, 0.72, 0.14, mats["chrome_steel"]),
        ("FrontManifold_Red2",    8.90, 0.72, 0.13, mats["safety_red"]),
        ("FrontManifold_Yellow3", 9.25, 0.72, 0.12, mats["safety_yellow"]),
        ("FrontManifold_SilverHi",8.90, 1.32, 0.12, mats["chrome_steel"]),
    ]
    for pname, py, pz, pr, pmat in front_pipes:
        add_pipe_run(pname, [(-19.0, py, pz), (19.5, py, pz)], pr, pmat, col, segs=16, flanges=True, flange_mat=mats["galv_steel"])
    # Visible red gate valve handwheels along the front manifold
    for vx in (-12.5, -6.5, 6.5, 12.5):
        add_cyl(f"FrontValveBody_{vx}", 0.19, 0.22, (vx, 8.90, 1.32), (0, math.pi * 0.5, 0), segs=14, mat=mats["safety_red"], col=col)
        add_cyl(f"FrontValveStem_{vx}", 0.03, 0.38, (vx, 8.90, 1.54), segs=10, mat=mats["chrome_steel"], col=col)
        bpy.ops.mesh.primitive_torus_add(major_radius=0.19, minor_radius=0.025, location=(vx, 8.90, 1.74))
        vw = bpy.context.active_object
        vw.name = f"FrontValveWheel_{vx}"
        vw.data.materials.append(mats["safety_red"])
        set_smooth(vw, 45.0)
        link_obj(vw, col)

    # Supply pipes crossing over front bund wall down to Bay 2 loading islands
    for ix, pmat in ((-3.55, mats["safety_red"]), (-3.15, mats["safety_yellow"]),
                     (3.15, mats["chrome_steel"]), (3.55, mats["safety_red"])):
        add_pipe_run(f"BaySupply_{ix:.2f}", [
            (ix, 11.4, 0.58),
            (ix, 10.6, 2.35),
            (ix, 9.4, 2.35),
            (ix, 9.4, 0.35),
            (ix, 4.2, 0.35),
        ], 0.11, pmat, col, segs=14, bevel_r=0.2, flanges=True, flange_mat=mats["galv_steel"])


def build_lattice_high_mast(name, base_xy, height, aim_xy, mats, col):
    """Build a real tapered 4-leg galvanized steel lattice high-mast floodlight tower."""
    bx, by = base_xy
    # Chamfered concrete plinth
    add_box(f"{name}_Plinth", (1.45, 1.45, 0.72), (bx, by, 0.36), mat=mats["concrete"], col=col, bevel=0.05)

    z0 = 0.72
    w_bot = 0.52
    w_top = 0.19
    n_bays = 12
    dz = (height - z0) / n_bays

    def corner_pt(z_val, sx, sy):
        t = (z_val - z0) / (height - z0)
        hw = w_bot * (1.0 - t) + w_top * t
        return Vector((bx + sx * hw, by + sy * hw, z_val))

    # 4 continuous tapered corner legs
    for sx in (-1, 1):
        for sy in (-1, 1):
            p_lo = corner_pt(z0, sx, sy)
            p_hi = corner_pt(height, sx, sy)
            add_strut(f"{name}_Leg_{sx}_{sy}", p_lo, p_hi, 0.042, mats["galv_steel"], col, segs=8)

    # Horizontal & diagonal X-bracing struts across all 4 faces
    faces = [((-1, -1), (1, -1)), ((1, -1), (1, 1)), ((1, 1), (-1, 1)), ((-1, 1), (-1, -1))]
    for b in range(n_bays):
        za = z0 + b * dz
        zb = z0 + (b + 1) * dz
        for f_idx, ((ax, ay), (cx, cy)) in enumerate(faces):
            pa0 = corner_pt(za, ax, ay)
            pc0 = corner_pt(za, cx, cy)
            pa1 = corner_pt(zb, ax, ay)
            pc1 = corner_pt(zb, cx, cy)
            # Horizontal bar at top of bay
            add_strut(f"{name}_H_{b}_{f_idx}", pa1, pc1, 0.022, mats["galv_steel"], col, segs=6)
            # Alternating X-bracing diagonals
            add_strut(f"{name}_D1_{b}_{f_idx}", pa0, pc1, 0.018, mats["galv_steel"], col, segs=6)
            add_strut(f"{name}_D2_{b}_{f_idx}", pc0, pa1, 0.018, mats["galv_steel"], col, segs=6)

    # Top floodlight head cluster ring & 6 angled floodlight housings
    aim_ang = math.atan2(aim_xy[1] - by, aim_xy[0] - bx) - math.pi * 0.5
    add_cyl(f"{name}_HeadRing", 0.72, 0.14, (bx, by, height + 0.08), segs=24, mat=mats["galv_steel"], col=col)
    add_box(f"{name}_CrossBar", (2.35, 0.16, 0.16), (bx, by, height + 0.25),
            (0, 0, aim_ang), mat=mats["galv_steel"], col=col)

    dir_x = Vector((math.cos(aim_ang), math.sin(aim_ang), 0))
    dir_fwd = Vector((-math.sin(aim_ang), math.cos(aim_ang), 0))
    for lx in (-0.95, -0.57, -0.19, 0.19, 0.57, 0.95):
        f_pos = Vector((bx, by, height + 0.44)) + dir_x * lx + dir_fwd * 0.12
        add_box(f"{name}_Lamp_{lx:.2f}", (0.30, 0.20, 0.24), f_pos,
                (math.radians(-26), 0, aim_ang), mat=mats["chassis_dark"], col=col, bevel=0.015)
        l_pos = f_pos + dir_fwd * 0.10 + Vector((0, 0, -0.04))
        add_box(f"{name}_Lens_{lx:.2f}", (0.24, 0.04, 0.18), l_pos,
                (math.radians(-26), 0, aim_ang), mat=mats["flood_lens"], col=col)


def build_streetlight_pole(name, base_xy, yaw, mats, col):
    """Tall slender galvanized streetlight pole with curved outreach arm and cobra-head luminaire."""
    bx, by = base_xy
    add_cyl(f"{name}_Base", 0.16, 0.45, (bx, by, 0.225), segs=16, mat=mats["concrete"], col=col)
    add_cyl(f"{name}_Pole", 0.085, 9.2, (bx, by, 5.05), segs=16, r2=0.048, mat=mats["galv_steel"], col=col)
    dx, dy = math.cos(yaw), math.sin(yaw)
    add_pipe_run(f"{name}_Arm", [
        (bx, by, 9.55),
        (bx + dx * 0.45, by + dy * 0.45, 10.15),
        (bx + dx * 1.65, by + dy * 1.65, 10.35),
    ], 0.036, mats["galv_steel"], col, segs=10, bevel_r=0.35, flanges=False)
    lx, ly = bx + dx * 1.85, by + dy * 1.85
    add_box(f"{name}_Head", (0.58, 0.24, 0.12), (lx, ly, 10.35), (0, 0, yaw),
            mat=mats["galv_steel"], col=col, bevel=0.025)
    add_box(f"{name}_Lens", (0.42, 0.18, 0.03), (lx, ly, 10.28), (0, 0, yaw), mat=mats["flood_lens"], col=col)


def build_control_shed(mats):
    col = get_collection("05_Control_Shed")
    # Corrugated grey/blue steel depot control shed on left side of forecourt
    sx, sy = -17.2, 2.2
    sw, sd, sh = 5.4, 8.2, 3.35

    # Concrete floor slab
    add_box("Shed_Slab", (sw + 0.8, sd + 0.8, 0.24), (sx, sy, 0.12), mat=mats["concrete"], col=col, bevel=0.02)
    # Corrugated grey/blue steel main walls
    add_box("Shed_Walls", (sw, sd, sh), (sx, sy, 0.24 + sh * 0.5), mat=mats["shed_corrugated"], col=col, uv_scale=0.35)
    # Sloped corrugated roof with generous overhanging eaves
    add_box("Shed_Roof", (sw + 1.2, sd + 1.1, 0.14), (sx, sy, 0.24 + sh + 0.28),
            (0, math.radians(-6.5), 0), mat=mats["roof_corrugated"], col=col, uv_scale=0.35)
    # Steel corner trim flashings
    for ox in (-sw * 0.5, sw * 0.5):
        for oy in (-sd * 0.5, sd * 0.5):
            add_box(f"Shed_Trim_{ox:.1f}_{oy:.1f}", (0.14, 0.14, sh + 0.1),
                    (sx + ox, sy + oy, 0.24 + sh * 0.5), mat=mats["gantry_blue"], col=col)

    # Recessed steel security door facing apron (+X side)
    door_x = sx + sw * 0.5 + 0.03
    add_box("Shed_DoorFrame", (0.10, 1.15, 2.22), (door_x, sy - 2.1, 1.35), mat=mats["chassis_dark"], col=col)
    add_box("Shed_Door", (0.06, 0.98, 2.10), (door_x + 0.02, sy - 2.1, 1.30), mat=mats["gantry_blue"], col=col)
    # Barred office window facing apron (+X side)
    add_box("Shed_WinFrame", (0.12, 2.35, 1.25), (door_x, sy + 1.15, 1.98), mat=mats["chassis_dark"], col=col)
    add_box("Shed_WinGlass", (0.06, 2.18, 1.10), (door_x + 0.02, sy + 1.15, 1.98), mat=mats["glass_dark"], col=col)
    for b_off in (-0.8, -0.4, 0.0, 0.4, 0.8):
        add_cyl(f"Shed_WinBar_{b_off:.1f}", 0.012, 1.12, (door_x + 0.06, sy + 1.15 + b_off, 1.98),
                segs=8, mat=mats["chassis_dark"], col=col)
    # Exterior AC condenser unit
    add_box("Shed_AC", (0.42, 0.88, 0.64), (door_x + 0.22, sy + 3.15, 2.15), mat=mats["tank_white"], col=col, bevel=0.02)
    add_cyl("Shed_ACFan", 0.24, 0.06, (door_x + 0.43, sy + 3.05, 2.15), (0, math.pi * 0.5, 0), segs=18, mat=mats["chassis_dark"], col=col)

    # Crisp NOIC Control Office sign mounted above window/door
    add_sign_panel("Shed_Sign", 2.8, 0.92, (door_x + 0.08, sy + 0.2, 3.08),
                   (0, 0, math.pi * 0.5), mats["control_sign"], mats["chassis_dark"], col)


def build_perimeter_fence(mats):
    col = get_collection("06_Perimeter_Fence")
    fence_h = 2.55

    def add_fence_run(name, p_start, p_end, outward_dir):
        v1, v2 = Vector(p_start), Vector(p_end)
        diff = v2 - v1
        L = diff.length
        ang = math.atan2(diff.y, diff.x)
        dir_v = diff.normalized()
        out_v = Vector(outward_dir).normalized()

        # Posts every 3.2m + 45-degree barbed-wire top arms
        n_posts = max(2, int(L / 3.2) + 1)
        arm_tips = [[], [], []]
        for i in range(n_posts):
            t = i / (n_posts - 1)
            pos = v1 + diff * t
            add_cyl(f"{name}_Post_{i}", 0.036, fence_h, (pos.x, pos.y, fence_h * 0.5),
                    segs=10, mat=mats["galv_steel"], col=col)
            # 45-degree outward barbed-wire arm
            p_top = Vector((pos.x, pos.y, fence_h))
            p_tip = p_top + out_v * 0.48 + Vector((0, 0, 0.48))
            add_strut(f"{name}_Arm_{i}", p_top, p_tip, 0.022, mats["galv_steel"], col, segs=6)
            for s_idx, frac in enumerate((0.35, 0.68, 1.0)):
                arm_tips[s_idx].append(p_top.lerp(p_tip, frac))

        # Top & bottom horizontal tension rails
        mid = (v1 + v2) * 0.5
        add_strut(f"{name}_TopRail", (v1.x, v1.y, fence_h - 0.05), (v2.x, v2.y, fence_h - 0.05),
                  0.024, mats["galv_steel"], col, segs=8)
        add_strut(f"{name}_BotRail", (v1.x, v1.y, 0.14), (v2.x, v2.y, 0.14),
                  0.024, mats["galv_steel"], col, segs=8)

        # 3 taut barbed-wire strands along the angled top arms
        for s_idx in range(3):
            add_strut(f"{name}_Barb_{s_idx}", arm_tips[s_idx][0], arm_tips[s_idx][-1],
                      0.009, mats["galv_steel"], col, segs=6)

        # Transparent diamond chain-link mesh plane
        bm = bmesh.new()
        hl = L * 0.5
        hh = (fence_h - 0.16) * 0.5
        v0 = bm.verts.new((-hl, 0, -hh))
        v1b = bm.verts.new((hl, 0, -hh))
        v2b = bm.verts.new((hl, 0, hh))
        v3 = bm.verts.new((-hl, 0, hh))
        f = bm.faces.new((v0, v1b, v2b, v3))
        uv_layer = bm.loops.layers.uv.verify()
        rep_u = L / 2.2
        for loop, uv in zip(f.loops, [(0, 0), (rep_u, 0), (rep_u, 1.0), (0, 1.0)]):
            loop[uv_layer].uv = uv
        mesh = bpy.data.meshes.new(f"{name}_Mesh")
        bm.to_mesh(mesh)
        bm.free()
        obj = bpy.data.objects.new(f"{name}_Mesh", mesh)
        obj.location = (mid.x, mid.y, 0.14 + hh)
        obj.rotation_euler = (0, 0, ang)
        obj.data.materials.append(mats["chainlink"])
        link_obj(obj, col)

    # Left, Right, and Back security perimeter fence runs
    add_fence_run("Fence_Left",  (-24.2, -16.0, 0), (-24.2, 31.8, 0), (-1, 0, 0))
    add_fence_run("Fence_Right", (25.2, -16.0, 0),  (25.2, 31.8, 0),  (1, 0, 0))
    add_fence_run("Fence_Back",  (-24.2, 31.8, 0),  (25.2, 31.8, 0),  (0, 1, 0))


def build_towers_and_props(mats):
    t_col = get_collection("07_HighMast_Towers_and_Poles")
    # 3 Tall Galvanized Steel Lattice High-Mast Floodlight Towers
    build_lattice_high_mast("HighMast_Left",  (-21.2, 7.2),  16.8, (0.0, 1.0),  mats, t_col)
    build_lattice_high_mast("HighMast_Right", (18.8, 6.8),   15.2, (0.0, 1.0),  mats, t_col)
    build_lattice_high_mast("HighMast_Back",  (3.8, 30.6),   21.5, (0.0, 12.0), mats, t_col)

    # Tall slender galvanized streetlight poles along apron & perimeter
    build_streetlight_pole("StreetLight_L1", (-23.2, -8.5),  0.0,            mats, t_col)
    build_streetlight_pole("StreetLight_L2", (-23.2, 16.5),  0.0,            mats, t_col)
    build_streetlight_pole("StreetLight_R1", (23.6, -6.5),   math.pi,        mats, t_col)
    build_streetlight_pole("StreetLight_R2", (23.6, 15.5),   math.pi,        mats, t_col)

    # Real Poly Haven CC0 3D Props (zero floating, placed accurately on slabs & ground!)
    p_col = get_collection("08_PolyHaven_Props_and_Trees")

    # Fire extinguishers on Bay 2 concrete loading islands (Z = 0.24 slab top)
    place_prop("korean_fire_extinguisher_01", (-3.55, -2.15, 0.24), rot_z=0.4, scale=1.35, col=p_col)
    place_prop("korean_fire_extinguisher_01", (3.55, -2.15, 0.24), rot_z=-0.6, scale=1.35, col=p_col)
    place_prop("korean_fire_extinguisher_01", (-14.3, -1.6, 0.24), rot_z=1.2, scale=1.35, col=p_col)

    # Fire hydrants near bund & loading apron
    place_prop("fire_hydrant", (-13.6, 8.4, 0.0), rot_z=0.0, scale=1.15, col=p_col)
    place_prop("fire_hydrant", (14.2, 8.4, 0.0), rot_z=0.0, scale=1.15, col=p_col)

    # Oil/lubricant steel drums grouped cleanly near control shed & bund edge
    place_prop("Barrel_01", (-14.8, 3.2, 0.0), rot_z=0.3, scale=1.05, col=p_col)
    place_prop("Barrel_01", (-14.1, 3.5, 0.0), rot_z=1.8, scale=1.05, col=p_col)
    place_prop("Barrel_01", (14.8, 2.5, 0.0), rot_z=0.9, scale=1.05, col=p_col)
    place_prop("Barrel_01", (15.5, 2.8, 0.0), rot_z=2.4, scale=1.05, col=p_col)

    # Electrical power control box mounted by control shed
    place_prop("power_box_01", (-14.45, -0.6, 0.24), rot_z=math.pi * 0.5, scale=1.1, col=p_col)

    # Concrete road safety barriers protecting depot forecourt flank
    for by in (-11.5, -8.5, -5.5):
        place_prop("concrete_road_barrier", (18.5, by, 0.0), rot_z=math.pi * 0.5, scale=1.0, col=p_col)

    # Harare Msasa & Eucalyptus trees (detailed branching trunks + instanced Poly Haven shrub_01 foliage crowns)
    bark_mat = make_simple_mat("Mat_TreeBark", (0.20, 0.16, 0.12), rough=0.88, metallic=0.0)
    msasa_green = (0.15, 0.27, 0.09)
    tree_specs = [
        # Left outside fence (X < -25.5)
        ((-28.2, -5.5),  8.5, 0.4,  "msasa"),
        ((-30.0, 6.5),  12.5, 1.2,  "euc"),
        ((-28.8, 19.5),  9.8, 2.1,  "msasa"),
        ((-27.5, 34.0), 13.5, 0.7,  "euc"),
        # Back treeline behind storage tanks (Y > 33.5)
        ((-18.5, 36.0), 14.0, 1.8,  "euc"),
        ((-7.5,  37.0), 11.2, 0.3,  "msasa"),
        ((5.5,   37.5), 14.5, 2.6,  "euc"),
        ((17.5,  36.0), 12.0, 1.1,  "msasa"),
        # Right outside fence (X > 26.5) — lush Harare eucalyptus & msasa treeline
        ((29.2,  28.5), 14.5, 0.9,  "euc"),
        ((33.0,  22.0), 11.8, 1.7,  "msasa"),
        ((28.8,  14.5), 10.8, 2.3,  "msasa"),
        ((34.5,   8.0), 15.0, 0.5,  "euc"),
        ((30.0,   2.0), 12.8, 1.5,  "euc"),
        ((33.5,  -4.5), 10.5, 2.8,  "msasa"),
        ((29.0,  -9.5),  9.2, 0.2,  "msasa"),
    ]
    for tidx, ((tx, ty), th, yaw, kind) in enumerate(tree_specs):
        trunk_r = 0.24 if kind == "euc" else 0.28
        trunk_h = th * (0.62 if kind == "euc" else 0.44)
        # Main tapered trunk
        add_cyl(f"TreeTrunk_{tidx}", trunk_r, trunk_h, (tx, ty, trunk_h * 0.5 - 0.04),
                (math.radians(2.0 * math.sin(yaw)), math.radians(2.0 * math.cos(yaw)), yaw),
                segs=10, r2=trunk_r * 0.55, mat=bark_mat, col=p_col)
        # 4 forked primary limbs + Poly Haven shrub_01 foliage clusters forming natural canopy
        n_limbs = 3
        spread = 2.0 if kind == "euc" else 3.0
        for li in range(n_limbs):
            ang = yaw + (li / n_limbs) * 2.0 * math.pi + 0.3
            bx = tx + math.cos(ang) * spread * 0.7
            by = ty + math.sin(ang) * spread * 0.7
            bz = trunk_h + (1.6 if kind == "euc" else 1.1) + (li % 2) * 0.7
            add_strut(f"TreeLimb_{tidx}_{li}", (tx, ty, trunk_h * 0.82), (bx, by, bz),
                      trunk_r * 0.32, bark_mat, p_col, segs=6)
        # Organic sculpted eucalyptus/msasa foliage canopy clusters (fast Cycles, zero stacked-alpha lag)
        fol_mat = mats.get("foliage_euc" if kind == "euc" else "foliage_msasa")
        if fol_mat is None:
            fol_mat = make_pbr_mat(
                "Mat_FoliageEuc" if kind == "euc" else "Mat_FoliageMsasa",
                "gravel_concrete", uv_scale=(3, 3),
                tint=(0.14, 0.25, 0.11) if kind == "euc" else (0.19, 0.28, 0.09),
                tint_fac=0.88, rough_mul=0.5, rough_add=0.45, metallic_override=0.0, normal_strength=0.9
            )
            mats["foliage_euc" if kind == "euc" else "foliage_msasa"] = fol_mat
        rng = random.Random(100 + tidx)
        n_clumps = 18 if kind == "euc" else 22
        bm_can = bmesh.new()
        for ci in range(n_clumps):
            a = yaw + (ci / n_clumps) * 2.0 * math.pi * 2.3 + rng.uniform(-0.4, 0.4)
            rad_off = rng.uniform(0.2, 2.4 if kind == "euc" else 3.6) if ci > 1 else rng.uniform(0.0, 0.5)
            cx = tx + math.cos(a) * rad_off
            cy = ty + math.sin(a) * rad_off
            cz = trunk_h + rng.uniform(0.4, 4.2 if kind == "euc" else 2.4)
            cr = rng.uniform(0.75, 1.35 if kind == "euc" else 1.55)
            ret = bmesh.ops.create_icosphere(bm_can, subdivisions=2, radius=cr)
            for v in ret["verts"]:
                # High-frequency jagged organic leafy crown silhouette
                n_fac = 1.0 + 0.28 * math.sin(v.co.x * 5.2 + ci * 1.7) * math.cos(v.co.y * 4.8 - ci) * math.sin(v.co.z * 4.5 + tidx)
                v.co.x *= n_fac * (1.15 if kind == "msasa" else 0.88)
                v.co.y *= n_fac * (1.15 if kind == "msasa" else 0.88)
                v.co.z *= n_fac * (0.62 if kind == "msasa" else 1.18)
                v.co += Vector((cx, cy, cz))
        mesh_can = bpy.data.meshes.new(f"TreeCanopy_{tidx}")
        bm_can.to_mesh(mesh_can)
        bm_can.free()
        apply_box_uv(mesh_can, 0.5)
        obj_can = bpy.data.objects.new(f"TreeCanopy_{tidx}", mesh_can)
        obj_can.data.materials.append(fol_mat)
        set_smooth(obj_can, 50.0)
        link_obj(obj_can, p_col)

    # Low scrub bushes along red-earth verge outside fence (fast sculpted organic shrubs)
    scrub_mat = mats.get("foliage_msasa") or make_simple_mat("Mat_Scrub", (0.18, 0.26, 0.09), rough=0.85)
    shrub_coords = [
        (-26.5, -8.5), (-26.8, 4.5), (-26.4, 16.0), (27.2, -2.0), (27.5, 12.0), (27.0, 24.0),
    ]
    for idx, (sx, sy) in enumerate(shrub_coords):
        bm_s = bmesh.new()
        r0 = 0.75 + (idx % 3) * 0.22
        ret = bmesh.ops.create_icosphere(bm_s, subdivisions=2, radius=r0)
        for v in ret["verts"]:
            v.co.z *= 0.65
            v.co *= 1.0 + 0.2 * math.sin(v.co.x * 4.0 + idx) * math.cos(v.co.y * 3.5)
        ms = bpy.data.meshes.new(f"VergeScrub_{idx}")
        bm_s.to_mesh(ms); bm_s.free(); apply_box_uv(ms, 0.6)
        os_obj = bpy.data.objects.new(f"VergeScrub_{idx}", ms)
        os_obj.location = (sx, sy, r0 * 0.42 - 0.04)
        os_obj.data.materials.append(scrub_mat)
        set_smooth(os_obj, 50.0)
        link_obj(os_obj, p_col)


# ---------------------------------------------------------------------------
# 7. LIGHTING, SKY HDRI, CAMERA & CYCLES RENDER SETUP
# ---------------------------------------------------------------------------
def setup_world_and_camera():
    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    scene.cycles.device = 'CPU'
    scene.cycles.use_denoising = False
    scene.cycles.samples = 56
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.028
    scene.cycles.adaptive_min_samples = 12
    scene.cycles.max_bounces = 6
    scene.cycles.diffuse_bounces = 2
    scene.cycles.glossy_bounces = 1
    scene.cycles.transmission_bounces = 1
    scene.cycles.transparent_max_bounces = 3
    scene.cycles.sample_clamp_direct = 10.0
    scene.cycles.sample_clamp_indirect = 3.0
    scene.cycles.use_auto_tile = False
    scene.render.threads_mode = 'AUTO' 

    scene.render.resolution_x = 1280
    scene.render.resolution_y = 720
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = 'PNG'
    scene.render.filepath = PNG_OUT

    # Filmic Medium High Contrast — crisp bright Harare Highveld daylight
    scene.view_settings.view_transform = 'Filmic'
    scene.view_settings.look = 'Medium High Contrast'
    scene.view_settings.exposure = 0.15
    scene.view_settings.gamma = 1.0

    # World HDRI: kloofendal_48d_partly_cloudy_puresky (South African Highveld crisp blue sky!)
    world = bpy.data.worlds.new("Harare_Highveld_Sky")
    scene.world = world
    world.use_nodes = True
    world.cycles.sampling_method = 'MANUAL'
    world.cycles.sample_map_resolution = 256
    nt = world.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputWorld")
    bg = nt.nodes.new("ShaderNodeBackground")
    bg.inputs["Strength"].default_value = 1.25
    nt.links.new(bg.outputs["Background"], out.inputs["Surface"])

    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    # Rotate sky so bright blue sky & light white clouds sit behind the tanks and sun rakes from front-left
    mp.inputs["Rotation"].default_value = (0.0, 0.0, math.radians(145.0))
    nt.links.new(tc.outputs["Generated"], mp.inputs["Vector"])

    env = nt.nodes.new("ShaderNodeTexEnvironment")
    hdri_path = os.path.join(CACHE_DIR, "hdri", "kloofendal_48d_partly_cloudy_puresky_2k.hdr")
    env.image = _load_image(hdri_path, 'Linear')
    nt.links.new(mp.outputs["Vector"], env.inputs["Vector"])

    # Slight saturation boost for crisp Highveld blue sky clarity
    hsv = nt.nodes.new("ShaderNodeHueSaturation")
    hsv.inputs["Saturation"].default_value = 1.18
    hsv.inputs["Value"].default_value = 1.08
    nt.links.new(env.outputs["Color"], hsv.inputs["Color"])
    nt.links.new(hsv.outputs["Color"], bg.inputs["Color"])

    # Crisp Harare Highveld Sun Lamp matching afternoon sun angle (raking across tankers & drainage grating)
    sun_data = bpy.data.lights.new("Harare_Highveld_Sun", type='SUN')
    sun_data.energy = 4.2
    sun_data.color = (1.0, 0.96, 0.90)
    sun_data.angle = math.radians(0.65)
    sun_obj = bpy.data.objects.new("Harare_Highveld_Sun", sun_data)
    sun_obj.rotation_euler = (math.radians(46.0), math.radians(12.0), math.radians(-38.0))
    scene.collection.objects.link(sun_obj)

    # Hero documentary-angle camera capturing:
    # - Foreground diagonal galvanized steel drainage trench grating across dark weathered asphalt
    # - Row of 3 cylindrical bulk fuel tanker trailers at Bay 2 loading gantry
    # - Corrugated grey/blue steel control shed on left
    # - 4 massive white vertical storage tanks with red/yellow bands, spiral stairs & pipe manifolds behind
    # - Tall lattice high-mast floodlight towers & slender streetlights rising into crisp blue sky
    # - Chain-link fence + red-earth verge & eucalyptus/msasa trees framing the perimeter
    cam_data = bpy.data.cameras.new("Hero_Cam")
    cam_data.lens = 25.0
    cam_data.clip_start = 0.2
    cam_data.clip_end = 400.0
    cam_obj = bpy.data.objects.new("Hero_Cam", cam_data)
    cam_pos = Vector((-14.2, -21.2, 5.6))
    target = Vector((0.2, 7.2, 5.1))
    cam_obj.location = cam_pos
    cam_obj.rotation_euler = (target - cam_pos).to_track_quat('-Z', 'Y').to_euler()
    scene.collection.objects.link(cam_obj)
    scene.camera = cam_obj


# ---------------------------------------------------------------------------
# 8. MAIN BUILD, RENDER & GLB EXPORT
# ---------------------------------------------------------------------------
def main():
    ensure_polyhaven_assets()
    gen_paths = generate_depot_textures()
    reset_scene()
    mats = build_materials(gen_paths)

    build_ground_and_drainage(mats)
    build_bay2_gantry(mats)
    build_storage_tanks_and_bund(mats)
    build_control_shed(mats)
    build_perimeter_fence(mats)
    build_towers_and_props(mats)
    setup_world_and_camera()

    # Render preview PNG first
    print(f"[Render] Rendering 1280x720 Cycles CPU preview to {PNG_OUT} ...")
    sys.stdout.flush(); bpy.ops.render.render(write_still=True)
    print(f"[Render] Complete: {PNG_OUT} ({os.path.getsize(PNG_OUT):,} bytes)")

    # Pack all external images & export final packed GLB
    print(f"[Export] Packing textures and exporting GLB to {GLB_OUT} ...")
    bpy.ops.file.pack_all()
    bpy.ops.export_scene.gltf(
        filepath=GLB_OUT,
        export_format='GLB',
        export_materials='EXPORT',
        export_texcoords=True,
        export_normals=True,
        export_image_format='AUTO',
        export_apply=True,
    )
    print(f"[Export] Complete: {GLB_OUT} ({os.path.getsize(GLB_OUT):,} bytes)")

if __name__ == "__main__":
    main()
