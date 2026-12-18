#!/usr/bin/env python3
"""
WPN-04: Bheki's Finite Suppressors (Graniteside Foundry, Harare, Zimbabwe)
Builds high-detail PBR 3D meshes for:
  1. Mk. I Oil-Filter Suppressor (matte blue/yellow weathered automotive oil canister + machined thread adapter)
  2. Mk. II Machined Monocore Suppressor (lathe-turned knurled steel cylinder + end-cap vents + heat discoloration)

Uses real Poly Haven CC0 1K PBR metal/rust maps:
  - blue_metal_plate (1K)
  - rusty_metal_02 (1K)
  - metal_plate (1K)

Run via:
  blender -b -t 2 --python build_wpn04_suppressors_pbr.py -- \
    --cache-dir /tmp/wpn04_work/pbr_cache \
    --out-glb /path/to/wpn04_suppressors_pbr.glb \
    --out-png /path/to/preview_wpn04_suppressors.png
"""

import argparse
import json
import math
import os
import subprocess
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

UA = "Mozilla/5.0 (compatible; Google-Agent; +https://developers.google.com/crawling/docs/crawlers-fetchers/google-agent)"
POLYHAVEN_ASSETS = ["blue_metal_plate", "rusty_metal_02", "metal_plate"]


def parse_args():
    argv = sys.argv
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    else:
        argv = []
    parser = argparse.ArgumentParser(description="Build WPN-04 Finite Suppressors PBR GLB and Preview")
    script_dir = os.path.dirname(os.path.abspath(__file__))
    repo_root = os.path.abspath(os.path.join(script_dir, "..", "..", "..", ".."))
    parser.add_argument(
        "--cache-dir",
        default="/tmp/wpn04_work/pbr_cache",
        help="Directory for Poly Haven 1K PBR map cache",
    )
    parser.add_argument(
        "--out-glb",
        default=os.path.join(repo_root, "assets", "models", "weapons", "wpn04_suppressors_pbr.glb"),
        help="Output GLB path",
    )
    parser.add_argument(
        "--out-png",
        default=os.path.join(repo_root, "assets", "renders", "wpn04", "preview_wpn04_suppressors.png"),
        help="Output preview PNG path",
    )
    return parser.parse_args(argv)


def ensure_polyhaven_maps(cache_dir: str) -> dict:
    """Download Poly Haven CC0 1K PBR maps using curl if not already cached."""
    os.makedirs(cache_dir, exist_ok=True)
    maps = {}
    for asset in POLYHAVEN_ASSETS:
        asset_dir = os.path.join(cache_dir, asset)
        os.makedirs(asset_dir, exist_ok=True)
        meta_path = os.path.join(asset_dir, "files.json")
        if not os.path.exists(meta_path):
            subprocess.run(
                ["curl", "-fsSL", "--retry", "5", "-A", UA, f"https://api.polyhaven.com/files/{asset}", "-o", meta_path],
                check=True,
            )
        with open(meta_path, "r", encoding="utf-8") as f:
            data = json.load(f)
        maps[asset] = {}
        for channel in ["Diffuse", "Rough", "Metal", "nor_gl", "AO"]:
            if channel in data and "1k" in data[channel]:
                fmt = "jpg" if "jpg" in data[channel]["1k"] else list(data[channel]["1k"].keys())[0]
                url = data[channel]["1k"][fmt]["url"]
                out_path = os.path.join(asset_dir, f"{asset}_{channel}_1k.{fmt}")
                if not os.path.exists(out_path):
                    subprocess.run(
                        ["curl", "-fsSL", "--retry", "5", "-A", UA, url, "-o", out_path],
                        check=True,
                    )
                maps[asset][channel] = out_path
    return maps


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def load_image(path: str, colorspace: str = "sRGB"):
    img = bpy.data.images.load(path, check_existing=True)
    img.colorspace_settings.name = colorspace
    try:
        img.pack()
    except Exception:
        pass
    return img


def make_pbr_material(
    name: str,
    diffuse_path: str,
    rough_path: str,
    normal_path: str,
    desaturate: bool = False,
    tint_rgb=(1.0, 1.0, 1.0),
    tint_fac: float = 0.0,
    blend_mode: str = "MULTIPLY",
    metallic_val: float = 0.75,
    roughness_scale: float = 1.0,
    normal_strength: float = 0.45,
    uv_scale=(2.0, 2.0, 2.0),
    rust_diffuse_path: str = None,
    rust_mix_fac: float = 0.0,
    heat_discolor: bool = False,
):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (900, 0)

    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (550, 0)
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tex_coord = nt.nodes.new("ShaderNodeTexCoord")
    tex_coord.location = (-950, 0)

    mapping = nt.nodes.new("ShaderNodeMapping")
    mapping.location = (-750, 0)
    mapping.inputs["Scale"].default_value = uv_scale
    nt.links.new(tex_coord.outputs["UV"], mapping.inputs["Vector"])

    # Base Diffuse
    tex_diff = nt.nodes.new("ShaderNodeTexImage")
    tex_diff.location = (-500, 300)
    tex_diff.image = load_image(diffuse_path, "sRGB")
    nt.links.new(mapping.outputs["Vector"], tex_diff.inputs["Vector"])

    color_out = tex_diff.outputs["Color"]

    # Optional desaturation (turns blue_metal_plate into clean brushed gunmetal steel)
    if desaturate:
        hsv = nt.nodes.new("ShaderNodeHueSaturation")
        hsv.location = (-280, 320)
        hsv.inputs["Saturation"].default_value = 0.08
        hsv.inputs["Value"].default_value = 1.35
        nt.links.new(color_out, hsv.inputs["Color"])
        color_out = hsv.outputs["Color"]

    # Optional tint
    if tint_fac > 0.0:
        mix_tint = nt.nodes.new("ShaderNodeMixRGB")
        mix_tint.blend_type = blend_mode
        mix_tint.location = (-80, 320)
        mix_tint.inputs["Fac"].default_value = tint_fac
        mix_tint.inputs["Color2"].default_value = (tint_rgb[0], tint_rgb[1], tint_rgb[2], 1.0)
        nt.links.new(color_out, mix_tint.inputs["Color1"])
        color_out = mix_tint.outputs["Color"]

    # Optional rust weathering overlay using real Poly Haven rusty_metal_02
    if rust_diffuse_path and rust_mix_fac > 0.0:
        tex_rust = nt.nodes.new("ShaderNodeTexImage")
        tex_rust.location = (-500, 560)
        tex_rust.image = load_image(rust_diffuse_path, "sRGB")
        nt.links.new(mapping.outputs["Vector"], tex_rust.inputs["Vector"])

        noise = nt.nodes.new("ShaderNodeTexNoise")
        noise.location = (-500, 760)
        noise.inputs["Scale"].default_value = 14.0
        noise.inputs["Detail"].default_value = 8.0
        noise.inputs["Roughness"].default_value = 0.65
        nt.links.new(tex_coord.outputs["Object"], noise.inputs["Vector"])

        ramp = nt.nodes.new("ShaderNodeValToRGB")
        ramp.location = (-250, 760)
        ramp.color_ramp.elements[0].position = max(0.10, 0.62 - rust_mix_fac * 0.35)
        ramp.color_ramp.elements[0].color = (0.0, 0.0, 0.0, 1.0)
        ramp.color_ramp.elements[1].position = min(0.95, 0.82 - rust_mix_fac * 0.20)
        ramp.color_ramp.elements[1].color = (rust_mix_fac, rust_mix_fac, rust_mix_fac, 1.0)
        nt.links.new(noise.outputs["Fac"], ramp.inputs["Fac"])

        mix_rust = nt.nodes.new("ShaderNodeMixRGB")
        mix_rust.blend_type = "MIX"
        mix_rust.location = (120, 380)
        nt.links.new(ramp.outputs["Color"], mix_rust.inputs["Fac"])
        nt.links.new(color_out, mix_rust.inputs["Color1"])
        nt.links.new(tex_rust.outputs["Color"], mix_rust.inputs["Color2"])
        color_out = mix_rust.outputs["Color"]

    # Optional axial heat-tempering discoloration (Mk. II muzzle end-cap & forward tube)
    if heat_discolor:
        sep = nt.nodes.new("ShaderNodeSeparateXYZ")
        sep.location = (-500, 840)
        nt.links.new(tex_coord.outputs["Object"], sep.inputs["Vector"])

        # Suppressor runs along -Z (rear = 0.0, muzzle = -0.180)
        map_z = nt.nodes.new("ShaderNodeMapRange")
        map_z.location = (-280, 840)
        map_z.inputs["From Min"].default_value = -0.181
        map_z.inputs["From Max"].default_value = -0.068
        map_z.inputs["To Min"].default_value = 0.0
        map_z.inputs["To Max"].default_value = 1.0
        nt.links.new(sep.outputs["Z"], map_z.inputs["Value"])

        heat_ramp = nt.nodes.new("ShaderNodeValToRGB")
        heat_ramp.location = (-40, 840)
        cr = heat_ramp.color_ramp
        # Muzzle tip (0.0): tempered steel blue -> iridescent purple -> straw/amber -> machined steel (1.0)
        cr.elements[0].position = 0.0
        cr.elements[0].color = (0.14, 0.24, 0.52, 1.0)  # tempered blue
        cr.elements[1].position = 0.94
        cr.elements[1].color = (0.72, 0.74, 0.76, 1.0)  # bare turned steel
        e1 = cr.elements.new(0.24)
        e1.color = (0.44, 0.20, 0.48, 1.0)  # heat purple
        e2 = cr.elements.new(0.48)
        e2.color = (0.72, 0.46, 0.16, 1.0)  # bronze / straw temper
        e3 = cr.elements.new(0.74)
        e3.color = (0.70, 0.65, 0.56, 1.0)  # warm steel transition
        nt.links.new(map_z.outputs["Result"], heat_ramp.inputs["Fac"])

        mix_heat = nt.nodes.new("ShaderNodeMixRGB")
        mix_heat.blend_type = "MULTIPLY"
        mix_heat.location = (280, 340)
        mix_heat.inputs["Fac"].default_value = 0.85
        nt.links.new(color_out, mix_heat.inputs["Color1"])
        nt.links.new(heat_ramp.outputs["Color"], mix_heat.inputs["Color2"])
        color_out = mix_heat.outputs["Color"]

    nt.links.new(color_out, bsdf.inputs["Base Color"])
    bsdf.inputs["Metallic"].default_value = metallic_val

    # Roughness
    tex_rough = nt.nodes.new("ShaderNodeTexImage")
    tex_rough.location = (-500, -220)
    tex_rough.image = load_image(rough_path, "Non-Color")
    nt.links.new(mapping.outputs["Vector"], tex_rough.inputs["Vector"])
    math_r = nt.nodes.new("ShaderNodeMath")
    math_r.operation = "MULTIPLY"
    math_r.use_clamp = True
    math_r.location = (160, -220)
    math_r.inputs[1].default_value = roughness_scale
    nt.links.new(tex_rough.outputs["Color"], math_r.inputs[0])
    nt.links.new(math_r.outputs["Value"], bsdf.inputs["Roughness"])

    # Normal
    tex_nor = nt.nodes.new("ShaderNodeTexImage")
    tex_nor.location = (-500, -480)
    tex_nor.image = load_image(normal_path, "Non-Color")
    nt.links.new(mapping.outputs["Vector"], tex_nor.inputs["Vector"])
    nor_map = nt.nodes.new("ShaderNodeNormalMap")
    nor_map.location = (160, -480)
    nor_map.inputs["Strength"].default_value = normal_strength
    nt.links.new(tex_nor.outputs["Color"], nor_map.inputs["Color"])
    nt.links.new(nor_map.outputs["Normal"], bsdf.inputs["Normal"])

    return mat


def make_dark_rubber_material(name: str, normal_path: str):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.03, 0.03, 0.035, 1.0)
    bsdf.inputs["Metallic"].default_value = 0.0
    bsdf.inputs["Roughness"].default_value = 0.78

    tex_coord = nt.nodes.new("ShaderNodeTexCoord")
    tex_nor = nt.nodes.new("ShaderNodeTexImage")
    tex_nor.image = load_image(normal_path, "Non-Color")
    nor_map = nt.nodes.new("ShaderNodeNormalMap")
    nor_map.inputs["Strength"].default_value = 0.20
    nt.links.new(tex_coord.outputs["UV"], tex_nor.inputs["Vector"])
    nt.links.new(tex_nor.outputs["Color"], nor_map.inputs["Color"])
    nt.links.new(nor_map.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def finalize_mesh(obj, smooth: bool = True, auto_smooth_angle: float = 38.0):
    mesh = obj.data
    if smooth:
        for p in mesh.polygons:
            p.use_smooth = True
        mesh.use_auto_smooth = True
        mesh.auto_smooth_angle = math.radians(auto_smooth_angle)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66.0), island_margin=0.02)
    bpy.ops.object.mode_set(mode="OBJECT")
    obj.select_set(False)


def create_lathe_object(name: str, profile_rz: list, segments: int, mat, parent=None, smooth=True):
    """Create a revolved mesh around the Z axis from [(r, z), ...] profile points."""
    bm = bmesh.new()
    rings = []
    for r, z in profile_rz:
        ring = []
        if r <= 1e-5:
            v = bm.verts.new((0.0, 0.0, z))
            ring.append(v)
        else:
            for i in range(segments):
                ang = (2.0 * math.pi * i) / segments
                v = bm.verts.new((r * math.cos(ang), r * math.sin(ang), z))
                ring.append(v)
        rings.append(ring)

    for idx in range(len(rings) - 1):
        r0 = rings[idx]
        r1 = rings[idx + 1]
        if len(r0) == 1 and len(r1) > 1:
            for i in range(segments):
                bm.faces.new((r0[0], r1[i], r1[(i + 1) % segments]))
        elif len(r0) > 1 and len(r1) == 1:
            for i in range(segments):
                bm.faces.new((r0[i], r0[(i + 1) % segments], r1[0]))
        elif len(r0) > 1 and len(r1) > 1:
            for i in range(segments):
                ni = (i + 1) % segments
                bm.faces.new((r0[i], r0[ni], r1[ni], r1[i]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    if parent:
        obj.parent = parent
    finalize_mesh(obj, smooth=smooth)
    return obj


def build_mk1_oil_filter(mats: dict) -> bpy.types.Object:
    """
    Mk. I Oil-Filter Suppressor (Graniteside Foundry improvised automotive oil canister).
    Oriented along -Z (rear CZ-75 thread adapter at Z=0.0, front fluted dome exit at Z=-0.155).
    Dimensions: ~68mm outer diameter canister, ~155mm total length incl. machined thread adapter.
    """
    root = bpy.data.objects.new("WPN04_Suppressor_Mk1", None)
    bpy.context.collection.objects.link(root)

    # 1. Machined CZ-75 Thread Adapter (Z = 0.000 to -0.025)
    adapter_profile = [
        (0.0052, 0.000),
        (0.0085, 0.000),
        (0.0092, -0.001),
    ]
    for t in range(5):
        z0 = -0.002 - t * 0.0018
        adapter_profile.append((0.0095, z0))
        adapter_profile.append((0.0086, z0 - 0.0009))
    adapter_profile.extend([
        (0.0118, -0.012),
        (0.0146, -0.013),
        (0.0146, -0.021),
        (0.0182, -0.022),
        (0.0182, -0.026),
        (0.0052, -0.026),
        (0.0052, 0.000),
    ])
    create_lathe_object("Mk1_ThreadAdapter", adapter_profile, 36, mats["machined_steel"], parent=root)

    # 2. Hexagonal Wrench Collar on Thread Adapter
    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=6,
        radius1=0.0138,
        radius2=0.0138,
        depth=0.0088,
        matrix=Matrix.Translation((0.0, 0.0, -0.0165)),
    )
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=0.0008, segments=2, affect="EDGES")
    mesh = bpy.data.meshes.new("Mk1_AdapterHexNut")
    bm.to_mesh(mesh)
    bm.free()
    hex_obj = bpy.data.objects.new("Mk1_AdapterHexNut", mesh)
    bpy.context.collection.objects.link(hex_obj)
    hex_obj.data.materials.append(mats["machined_steel"])
    hex_obj.parent = root
    finalize_mesh(hex_obj, smooth=False)

    # 3. Graniteside Foundry Hand-Brazed Weld Seam
    weld_profile = [
        (0.0175, -0.0245),
        (0.0208, -0.0255),
        (0.0215, -0.0272),
        (0.0195, -0.0285),
        (0.0175, -0.0275),
    ]
    create_lathe_object("Mk1_WeldSeam", weld_profile, 32, mats["rust_weld"], parent=root)

    # 4. Oil Filter Baseplate Crimp & Rubber Gasket Ring
    base_profile = [
        (0.0175, -0.0255),
        (0.0315, -0.0255),
        (0.0348, -0.0275),
        (0.0352, -0.0315),
        (0.0340, -0.0335),
        (0.0315, -0.0335),
    ]
    create_lathe_object("Mk1_BaseCrimp", base_profile, 48, mats["rust_weld"], parent=root)

    gasket_profile = [
        (0.0265, -0.0256),
        (0.0308, -0.0256),
        (0.0308, -0.0238),
        (0.0265, -0.0238),
        (0.0265, -0.0256),
    ]
    create_lathe_object("Mk1_RubberGasket", gasket_profile, 40, mats["rubber"], parent=root)

    # 5. Main Canister Body — Matte Weathered Automotive Blue (Rear)
    body_rear_profile = [
        (0.0340, -0.0332),
        (0.0342, -0.0350),
        (0.0342, -0.0715),
        (0.0338, -0.0720),
    ]
    create_lathe_object("Mk1_CanisterBlueRear", body_rear_profile, 48, mats["oil_blue"], parent=root)

    # 6. Weathered Industrial Yellow Mid-Band
    yellow_band_profile = [
        (0.0343, -0.0715),
        (0.0345, -0.0725),
        (0.0345, -0.1065),
        (0.0343, -0.1075),
    ]
    create_lathe_object("Mk1_CanisterYellowBand", yellow_band_profile, 48, mats["oil_yellow"], parent=root)

    for idx, z_pos in enumerate([-0.0748, -0.1042]):
        stripe_profile = [
            (0.0346, z_pos + 0.0016),
            (0.0347, z_pos),
            (0.0346, z_pos - 0.0016),
        ]
        create_lathe_object(f"Mk1_BandStripe_{idx}", stripe_profile, 48, mats["oil_blue"], parent=root)

    # 7. Front Blue Canister + 16-Flute Wrench Dome + Drilled Exit Bore
    body_front_profile = [
        (0.0338, -0.1070),
        (0.0342, -0.1075),
        (0.0342, -0.1360),
        (0.0328, -0.1420),
    ]
    create_lathe_object("Mk1_CanisterBlueFront", body_front_profile, 48, mats["oil_blue"], parent=root)

    bm = bmesh.new()
    flutes = 16
    ring_a, ring_b, ring_c, ring_bore_out, ring_bore_in = [], [], [], [], []
    for i in range(flutes):
        ang = (2.0 * math.pi * i) / flutes
        ring_a.append(bm.verts.new((0.0330 * math.cos(ang), 0.0330 * math.sin(ang), -0.1415)))
        ring_b.append(bm.verts.new((0.0308 * math.cos(ang), 0.0308 * math.sin(ang), -0.1510)))
        ring_c.append(bm.verts.new((0.0240 * math.cos(ang), 0.0240 * math.sin(ang), -0.1545)))
        ring_bore_out.append(bm.verts.new((0.0062 * math.cos(ang), 0.0062 * math.sin(ang), -0.1552)))
        ring_bore_in.append(bm.verts.new((0.0056 * math.cos(ang), 0.0056 * math.sin(ang), -0.1320)))

    for i in range(flutes):
        ni = (i + 1) % flutes
        bm.faces.new((ring_a[i], ring_a[ni], ring_b[ni], ring_b[i]))
        bm.faces.new((ring_b[i], ring_b[ni], ring_c[ni], ring_c[i]))
        bm.faces.new((ring_c[i], ring_c[ni], ring_bore_out[ni], ring_bore_out[i]))
        bm.faces.new((ring_bore_out[i], ring_bore_out[ni], ring_bore_in[ni], ring_bore_in[i]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("Mk1_FlutedNoseDome")
    bm.to_mesh(mesh)
    bm.free()
    dome_obj = bpy.data.objects.new("Mk1_FlutedNoseDome", mesh)
    bpy.context.collection.objects.link(dome_obj)
    dome_obj.data.materials.append(mats["oil_blue"])
    dome_obj.parent = root
    finalize_mesh(dome_obj, smooth=False)

    # 8. Scorched / Burred Drilled Exit Ring at Muzzle
    bore_ring_profile = [
        (0.0055, -0.1556),
        (0.0098, -0.1557),
        (0.0114, -0.1550),
        (0.0055, -0.1540),
    ]
    create_lathe_object("Mk1_DrilledExitRing", bore_ring_profile, 32, mats["rust_weld"], parent=root)

    return root


def build_mk2_monocore(mats: dict) -> bpy.types.Object:
    """
    Mk. II Machined Monocore Suppressor (Graniteside Foundry lathe-turned knurled steel cylinder).
    Oriented along -Z (rear CZ-75 piston mount at Z=0.0, vented end-cap at Z=-0.180).
    Dimensions: ~34mm outer diameter, ~180mm total length.
    """
    root = bpy.data.objects.new("WPN04_Suppressor_Mk2", None)
    bpy.context.collection.objects.link(root)

    # 1. Rear CZ-75 Booster / Piston Mount
    mount_profile = [
        (0.0052, 0.000),
        (0.0098, 0.000),
        (0.0108, -0.0015),
        (0.0108, -0.0075),
        (0.0138, -0.0090),
        (0.0138, -0.0165),
        (0.0162, -0.0185),
        (0.0162, -0.0240),
        (0.0052, -0.0240),
        (0.0052, 0.000),
    ]
    create_lathe_object("Mk2_BoosterMount", mount_profile, 40, mats["machined_steel"], parent=root)

    oring_profile = [
        (0.0138, -0.0110),
        (0.0145, -0.0118),
        (0.0145, -0.0132),
        (0.0138, -0.0140),
    ]
    create_lathe_object("Mk2_MountORing", oring_profile, 36, mats["rubber"], parent=root)

    # 2. Lathe-Turned Main Monocore Cylinder with Cooling Grooves & Heat Discoloration
    tube_profile = [
        (0.0162, -0.0235),
        (0.0172, -0.0255),
        (0.0172, -0.0680),
        (0.0165, -0.0695),
        (0.0165, -0.0725),
        (0.0172, -0.0740),
        (0.0172, -0.1080),
        (0.0165, -0.1095),
        (0.0165, -0.1125),
        (0.0172, -0.1140),
        (0.0172, -0.1460),
        (0.0165, -0.1475),
        (0.0165, -0.1505),
        (0.0172, -0.1520),
        (0.0172, -0.1690),
        (0.0158, -0.1725),
        (0.0158, -0.1790),
        (0.0140, -0.1805),
        (0.0056, -0.1805),
        (0.0056, -0.1450),
    ]
    create_lathe_object("Mk2_TurnedSteelTube", tube_profile, 48, mats["heat_steel"], parent=root)

    # 3. Geometric Diamond-Knurled Grip Band (Z = -0.030 to -0.064)
    bm = bmesh.new()
    cols = 32
    rows = 11
    z_start = -0.030
    z_end = -0.064
    dz = (z_end - z_start) / rows
    base_r = 0.0171
    peak_r = 0.0180
    for r_idx in range(rows):
        zc = z_start + (r_idx + 0.5) * dz
        phase = (math.pi / cols) if (r_idx % 2 == 1) else 0.0
        for c_idx in range(cols):
            ang = (2.0 * math.pi * c_idx) / cols + phase
            da = (math.pi / cols) * 0.85
            v_top = bm.verts.new((base_r * math.cos(ang), base_r * math.sin(ang), zc + dz * 0.48))
            v_bot = bm.verts.new((base_r * math.cos(ang), base_r * math.sin(ang), zc - dz * 0.48))
            v_lft = bm.verts.new((base_r * math.cos(ang - da), base_r * math.sin(ang - da), zc))
            v_rgt = bm.verts.new((base_r * math.cos(ang + da), base_r * math.sin(ang + da), zc))
            v_pk = bm.verts.new((peak_r * math.cos(ang), peak_r * math.sin(ang), zc))
            bm.faces.new((v_top, v_rgt, v_pk))
            bm.faces.new((v_rgt, v_bot, v_pk))
            bm.faces.new((v_bot, v_lft, v_pk))
            bm.faces.new((v_lft, v_top, v_pk))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("Mk2_KnurledGripBand")
    bm.to_mesh(mesh)
    bm.free()
    knurl_obj = bpy.data.objects.new("Mk2_KnurledGripBand", mesh)
    bpy.context.collection.objects.link(knurl_obj)
    knurl_obj.data.materials.append(mats["machined_steel"])
    knurl_obj.parent = root
    finalize_mesh(knurl_obj, smooth=False)

    # 4. End-Cap Radial Gas-Relief Vent Lugs & Carbon-Fouled Vent Ports
    bm = bmesh.new()
    num_vents = 6
    for i in range(num_vents):
        ang = (2.0 * math.pi * i) / num_vents
        rot_m = Matrix.Rotation(ang, 4, "Z")
        trans_m = Matrix.Translation((0.0110 * math.cos(ang), 0.0110 * math.sin(ang), -0.1785))
        bmesh.ops.create_cube(
            bm,
            size=1.0,
            matrix=trans_m @ rot_m @ Matrix.Diagonal((0.0055, 0.0032, 0.0052, 1.0)),
        )
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=0.0004, segments=2, affect="EDGES")
    mesh = bpy.data.meshes.new("Mk2_EndCapVentLugs")
    bm.to_mesh(mesh)
    bm.free()
    lugs_obj = bpy.data.objects.new("Mk2_EndCapVentLugs", mesh)
    bpy.context.collection.objects.link(lugs_obj)
    lugs_obj.data.materials.append(mats["heat_steel"])
    lugs_obj.parent = root
    finalize_mesh(lugs_obj, smooth=False)

    bm_v = bmesh.new()
    for i in range(num_vents):
        ang = (2.0 * math.pi * (i + 0.5)) / num_vents
        rot_m = Matrix.Rotation(ang, 4, "Z")
        trans_m = Matrix.Translation((0.0168 * math.cos(ang), 0.0168 * math.sin(ang), -0.1610))
        bmesh.ops.create_cube(
            bm_v,
            size=1.0,
            matrix=trans_m @ rot_m @ Matrix.Diagonal((0.0024, 0.0048, 0.0105, 1.0)),
        )
        trans_f = Matrix.Translation((0.0102 * math.cos(ang), 0.0102 * math.sin(ang), -0.1802))
        bmesh.ops.create_cone(
            bm_v,
            cap_ends=True,
            cap_tris=False,
            segments=12,
            radius1=0.0022,
            radius2=0.0022,
            depth=0.0020,
            matrix=trans_f,
        )
    mesh_v = bpy.data.meshes.new("Mk2_EndCapVentPorts")
    bm_v.to_mesh(mesh_v)
    bm_v.free()
    vents_obj = bpy.data.objects.new("Mk2_EndCapVentPorts", mesh_v)
    bpy.context.collection.objects.link(vents_obj)
    vents_obj.data.materials.append(mats["carbon_fouling"])
    vents_obj.parent = root
    finalize_mesh(vents_obj, smooth=False)

    return root


def export_glb(objects_roots: list, out_glb: str):
    os.makedirs(os.path.dirname(out_glb), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")

    def select_hierarchy(obj):
        obj.select_set(True)
        for ch in obj.children:
            select_hierarchy(ch)

    for root in objects_roots:
        select_hierarchy(root)

    bpy.ops.export_scene.gltf(
        filepath=out_glb,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
        export_image_format="JPEG",
        export_texcoords=True,
        export_normals=True,
    )


def setup_studio_and_render(mk1_root, mk2_root, mats: dict, out_png: str):
    """
    Arrange both suppressors horizontally across a dark Graniteside Foundry workbench
    so full lengths (rear thread adapters to muzzle exits/vents) are clearly framed.
    Remember: local -Z is the forward axis of each suppressor.
    Rotation (0, -90deg, yaw): local -Z points along +X!
    """
    os.makedirs(os.path.dirname(out_png), exist_ok=True)

    # Mk. I (rear/upper row): left-to-right (+X) from thread adapter (-0.085) to fluted muzzle (+0.070)
    mk1_root.location = (-0.082, 0.042, 0.0352)
    mk1_root.rotation_euler = (0.0, math.radians(-90.0), math.radians(-8.0))

    # Mk. II (front/lower row): right-to-left or left-to-right angled slightly toward camera to show muzzle vents + knurling!
    # Placing rear mount at (-0.095, -0.038) pointing toward (+0.085, -0.010) shows knurling on left & heat-tempered vented muzzle on right!
    mk2_root.location = (-0.092, -0.044, 0.0180)
    mk2_root.rotation_euler = (0.0, math.radians(-90.0), math.radians(10.0))

    # Dark oil-stained Graniteside Foundry steel workbench
    bpy.ops.mesh.primitive_plane_add(size=1.4, location=(0.0, 0.0, 0.0))
    bench = bpy.context.active_object
    bench.name = "Preview_Workbench"
    bench.data.materials.append(mats["workbench"])

    bpy.ops.mesh.primitive_plane_add(size=1.4, location=(0.0, 0.45, 0.35), rotation=(math.radians(90.0), 0.0, 0.0))
    back = bpy.context.active_object
    back.name = "Preview_Backdrop"
    back.data.materials.append(mats["workbench"])

    # World lighting (exact required Cycles settings)
    world = bpy.data.worlds.new("WPN04_StudioWorld")
    bpy.context.scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.035, 0.04, 0.05, 1.0)
        bg.inputs["Strength"].default_value = 0.35
    world.cycles.sampling_method = "MANUAL"
    world.cycles.sample_map_resolution = 128

    def add_area_light(name, loc, target, energy, color, size):
        ldata = bpy.data.lights.new(name=name, type="AREA")
        ldata.energy = energy
        ldata.color = color
        ldata.size = size
        lobj = bpy.data.objects.new(name, ldata)
        bpy.context.collection.objects.link(lobj)
        lobj.location = loc
        direction = Vector(target) - Vector(loc)
        lobj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
        return lobj

    # Balanced moody foundry studio 3-point lighting (no overexposure!)
    add_area_light("KeyLight", (-0.22, -0.32, 0.34), (0.0, 0.0, 0.025), 11.0, (1.0, 0.93, 0.82), 0.30)
    add_area_light("FillLight", (0.34, -0.26, 0.22), (0.0, 0.0, 0.025), 6.5, (0.76, 0.86, 1.0), 0.40)
    add_area_light("RimLight", (0.08, 0.32, 0.26), (0.0, 0.0, 0.025), 14.0, (1.0, 0.86, 0.68), 0.28)

    # Hero 3/4 camera slightly right-of-center to catch both muzzle vents/bores AND full side profiles
    cam_data = bpy.data.cameras.new("PreviewCamera")
    cam_data.lens = 52.0
    cam_obj = bpy.data.objects.new("PreviewCamera", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    cam_obj.location = (0.115, -0.255, 0.165)
    target = Vector((-0.002, -0.002, 0.024))
    cam_obj.rotation_euler = (target - cam_obj.location).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = cam_obj

    # Cycles render settings (exact WPN-04 requirements)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 16
    scene.cycles.use_denoising = False
    scene.render.resolution_x = 960
    scene.render.resolution_y = 540
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = out_png
    scene.view_settings.view_transform = "Filmic"
    scene.view_settings.look = "Medium High Contrast"

    bpy.ops.render.render(write_still=True)


def main():
    args = parse_args()
    maps = ensure_polyhaven_maps(args.cache_dir)
    reset_scene()

    mats = {
        "oil_blue": make_pbr_material(
            "Mat_WPN04_OilFilter_Blue",
            diffuse_path=maps["blue_metal_plate"]["Diffuse"],
            rough_path=maps["blue_metal_plate"]["Rough"],
            normal_path=maps["blue_metal_plate"]["nor_gl"],
            tint_rgb=(0.11, 0.28, 0.56),
            tint_fac=0.58,
            blend_mode="MULTIPLY",
            metallic_val=0.30,
            roughness_scale=1.18,
            normal_strength=0.45,
            uv_scale=(2.2, 2.2, 2.2),
            rust_diffuse_path=maps["rusty_metal_02"]["Diffuse"],
            rust_mix_fac=0.25,
        ),
        "oil_yellow": make_pbr_material(
            "Mat_WPN04_OilFilter_Yellow",
            diffuse_path=maps["blue_metal_plate"]["Diffuse"],
            rough_path=maps["blue_metal_plate"]["Rough"],
            normal_path=maps["blue_metal_plate"]["nor_gl"],
            desaturate=True,
            tint_rgb=(0.88, 0.62, 0.06),
            tint_fac=0.88,
            blend_mode="MULTIPLY",
            metallic_val=0.18,
            roughness_scale=1.20,
            normal_strength=0.35,
            uv_scale=(2.0, 2.0, 2.0),
            rust_diffuse_path=maps["rusty_metal_02"]["Diffuse"],
            rust_mix_fac=0.20,
        ),
        "machined_steel": make_pbr_material(
            "Mat_WPN04_MachinedSteel",
            diffuse_path=maps["blue_metal_plate"]["Diffuse"],
            rough_path=maps["blue_metal_plate"]["Rough"],
            normal_path=maps["blue_metal_plate"]["nor_gl"],
            desaturate=True,
            tint_rgb=(0.74, 0.76, 0.79),
            tint_fac=0.30,
            blend_mode="MULTIPLY",
            metallic_val=0.92,
            roughness_scale=0.52,
            normal_strength=0.28,
            uv_scale=(4.0, 4.0, 4.0),
        ),
        "heat_steel": make_pbr_material(
            "Mat_WPN04_Monocore_HeatSteel",
            diffuse_path=maps["blue_metal_plate"]["Diffuse"],
            rough_path=maps["blue_metal_plate"]["Rough"],
            normal_path=maps["blue_metal_plate"]["nor_gl"],
            desaturate=True,
            metallic_val=0.94,
            roughness_scale=0.46,
            normal_strength=0.26,
            uv_scale=(3.5, 3.5, 3.5),
            heat_discolor=True,
        ),
        "rust_weld": make_pbr_material(
            "Mat_WPN04_RustWeld",
            diffuse_path=maps["rusty_metal_02"]["Diffuse"],
            rough_path=maps["rusty_metal_02"]["Rough"],
            normal_path=maps["rusty_metal_02"]["nor_gl"],
            metallic_val=0.48,
            roughness_scale=1.05,
            normal_strength=0.75,
            uv_scale=(3.0, 3.0, 3.0),
        ),
        "carbon_fouling": make_pbr_material(
            "Mat_WPN04_CarbonFouling",
            diffuse_path=maps["rusty_metal_02"]["Diffuse"],
            rough_path=maps["rusty_metal_02"]["Rough"],
            normal_path=maps["rusty_metal_02"]["nor_gl"],
            tint_rgb=(0.05, 0.045, 0.045),
            tint_fac=0.90,
            blend_mode="MIX",
            metallic_val=0.25,
            roughness_scale=1.25,
            normal_strength=0.55,
            uv_scale=(4.0, 4.0, 4.0),
        ),
        "rubber": make_dark_rubber_material(
            "Mat_WPN04_GasketRubber",
            normal_path=maps["blue_metal_plate"]["nor_gl"],
        ),
        "workbench": make_pbr_material(
            "Mat_WPN04_PreviewBench",
            diffuse_path=maps["metal_plate"]["Diffuse"],
            rough_path=maps["metal_plate"]["Rough"],
            normal_path=maps["metal_plate"]["nor_gl"],
            desaturate=True,
            tint_rgb=(0.07, 0.075, 0.085),
            tint_fac=0.92,
            blend_mode="MULTIPLY",
            metallic_val=0.35,
            roughness_scale=1.25,
            normal_strength=0.30,
            uv_scale=(5.0, 5.0, 5.0),
        ),
    }

    mk1_root = build_mk1_oil_filter(mats)
    mk2_root = build_mk2_monocore(mats)

    # Export clean GLB containing ONLY the two suppressors
    mk1_root.location = (-0.06, 0.0, 0.0)
    mk2_root.location = (0.06, 0.0, 0.0)
    export_glb([mk1_root, mk2_root], args.out_glb)
    print(f"[WPN-04] Exported GLB: {args.out_glb} ({os.path.getsize(args.out_glb)} bytes)")

    # Arrange on dark Graniteside Foundry workbench and render 960x540 Cycles preview
    setup_studio_and_render(mk1_root, mk2_root, mats, args.out_png)
    print(f"[WPN-04] Rendered PNG: {args.out_png} ({os.path.getsize(args.out_png)} bytes)")


if __name__ == "__main__":
    main()
