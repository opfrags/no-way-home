#!/usr/bin/env python3
"""
WPN-05: Tendai's Bench-Tech & Non-Lethal Toolkit (No Way Home — Harare, Zimbabwe)
High-detail Blender PBR hero props laid out on an ESD repair bench mat.

Props:
  1. Micro-Soldering Iron (USB-C / battery portable)
  2. Titanium Spudger (pry/bypass tool)
  3. Improvised Capacitor Taser (non-lethal close-range stun)
  4. RFID Skimmer (badge cloning)
  5. Induction Cloner (keycard/transponder)
  6. Hood-Mounted EMP Coil (vehicle/electronics shorting)
  7. Diesel Sabotage Kit (sugar/water-injector & fuel valve wrench for M12/LOC-08 90s generator blackout)

Usage:
  blender -b -t 2 --python build_wpn05_bench_tech_pbr.py -- \
    --glb /path/to/wpn05_bench_tech_pbr.glb \
    --preview /path/to/preview_wpn05_bench_tech.png
"""

import argparse
import json
import math
import os
import subprocess
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

UA = "Mozilla/5.0 (compatible; Google-Agent; +https://developers.google.com/crawling/docs/crawlers-fetchers/google-agent)"

DEFAULT_STAGE = "/working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d/intermediate/batch3_staged/WPN-05"
DEFAULT_GLB = os.path.join(DEFAULT_STAGE, "assets/models/weapons/wpn05_bench_tech_pbr.glb")
DEFAULT_PREVIEW = os.path.join(DEFAULT_STAGE, "assets/renders/wpn05/preview_wpn05_bench_tech.png")
CACHE_DIR = "/tmp/wpn05_polyhaven_cache"


def parse_args():
    argv = sys.argv
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    else:
        argv = []
    parser = argparse.ArgumentParser(description="Build WPN-05 Bench-Tech Toolkit PBR GLB & preview.")
    parser.add_argument("--glb", default=DEFAULT_GLB)
    parser.add_argument("--preview", default=DEFAULT_PREVIEW)
    parser.add_argument("--cache", default=CACHE_DIR)
    return parser.parse_args(argv)


def curl_download(url: str, dst: str) -> str:
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    if os.path.exists(dst) and os.path.getsize(dst) > 256:
        return dst
    cmd = ["curl", "-fsSL", "--retry", "5", "--retry-delay", "1", "-A", UA, "-o", dst, url]
    subprocess.run(cmd, check=True)
    return dst


def fetch_polyhaven_texture_1k(asset_id: str, cache_dir: str) -> dict:
    meta_path = os.path.join(cache_dir, "meta", f"{asset_id}.json")
    curl_download(f"https://api.polyhaven.com/files/{asset_id}", meta_path)
    with open(meta_path, "r", encoding="utf-8") as f:
        data = json.load(f)

    out = {}
    tex_dir = os.path.join(cache_dir, "textures", asset_id)
    for map_key, candidates in [
        ("diff", ["Diffuse", "diff", "col"]),
        ("rough", ["Rough", "rough"]),
        ("nor", ["nor_gl", "Nor_GL", "Normal"]),
        ("metal", ["Metal", "metal", "metallic"]),
        ("ao", ["AO", "ao"]),
    ]:
        for cand in candidates:
            if cand in data and "1k" in data[cand]:
                fmt_block = data[cand]["1k"]
                for ext in ("jpg", "png"):
                    if ext in fmt_block and "url" in fmt_block[ext]:
                        url = fmt_block[ext]["url"]
                        fname = f"{asset_id}_{map_key}_1k.{ext}"
                        out[map_key] = curl_download(url, os.path.join(tex_dir, fname))
                        break
            if map_key in out:
                break
    return out


def fetch_polyhaven_hdri_1k(asset_id: str, cache_dir: str) -> str:
    meta_path = os.path.join(cache_dir, "meta", f"{asset_id}.json")
    curl_download(f"https://api.polyhaven.com/files/{asset_id}", meta_path)
    with open(meta_path, "r", encoding="utf-8") as f:
        data = json.load(f)
    hdri_block = data.get("hdri", {}).get("1k", {})
    for ext in ("hdr", "exr"):
        if ext in hdri_block and "url" in hdri_block[ext]:
            return curl_download(
                hdri_block[ext]["url"],
                os.path.join(cache_dir, "hdris", f"{asset_id}_1k.{ext}"),
            )
    raise RuntimeError(f"Could not resolve 1k HDRI URL for {asset_id}")


def set_bsdf_input(bsdf, names, value):
    for n in names:
        if n in bsdf.inputs:
            bsdf.inputs[n].default_value = value
            return


def load_image_cached(path: str, colorspace: str = "sRGB"):
    img = bpy.data.images.load(path, check_existing=True)
    try:
        img.colorspace_settings.name = colorspace
    except Exception:
        pass
    return img


def make_pbr_mat(
    name: str,
    tex_maps: dict = None,
    base_color=(0.5, 0.5, 0.5, 1.0),
    tint_factor=0.0,
    metallic=0.0,
    roughness=0.45,
    normal_strength=0.6,
    uv_scale=(2.0, 2.0, 2.0),
    emission_color=None,
    emission_strength=0.0,
    transmission=0.0,
    ior=1.45,
    clearcoat=0.0,
):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out_node = nt.nodes.new("ShaderNodeOutputMaterial")
    out_node.location = (600, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (250, 0)
    nt.links.new(bsdf.outputs["BSDF"], out_node.inputs["Surface"])

    set_bsdf_input(bsdf, ["Base Color"], base_color)
    set_bsdf_input(bsdf, ["Metallic"], metallic)
    set_bsdf_input(bsdf, ["Roughness"], roughness)
    set_bsdf_input(bsdf, ["Transmission", "Transmission Weight"], transmission)
    set_bsdf_input(bsdf, ["IOR"], ior)
    set_bsdf_input(bsdf, ["Clearcoat", "Coat Weight"], clearcoat)
    if emission_color is not None and emission_strength > 0.0:
        set_bsdf_input(bsdf, ["Emission", "Emission Color"], emission_color)
        set_bsdf_input(bsdf, ["Emission Strength"], emission_strength)

    if tex_maps:
        tc = nt.nodes.new("ShaderNodeTexCoord")
        tc.location = (-850, 0)
        mp = nt.nodes.new("ShaderNodeMapping")
        mp.location = (-650, 0)
        mp.inputs["Scale"].default_value = uv_scale
        nt.links.new(tc.outputs["Object"], mp.inputs["Vector"])

        if "diff" in tex_maps:
            tex_d = nt.nodes.new("ShaderNodeTexImage")
            tex_d.location = (-350, 260)
            tex_d.image = load_image_cached(tex_maps["diff"], "sRGB")
            tex_d.projection = "BOX"
            tex_d.projection_blend = 0.2
            nt.links.new(mp.outputs["Vector"], tex_d.inputs["Vector"])

            if tint_factor > 0.0:
                mix = nt.nodes.new("ShaderNodeMixRGB")
                mix.location = (-40, 240)
                mix.blend_type = "MIX"
                mix.inputs["Fac"].default_value = tint_factor
                mix.inputs["Color2"].default_value = base_color
                nt.links.new(tex_d.outputs["Color"], mix.inputs["Color1"])
                nt.links.new(mix.outputs["Color"], bsdf.inputs["Base Color"])
            else:
                nt.links.new(tex_d.outputs["Color"], bsdf.inputs["Base Color"])

        if "rough" in tex_maps:
            tex_r = nt.nodes.new("ShaderNodeTexImage")
            tex_r.location = (-350, -20)
            tex_r.image = load_image_cached(tex_maps["rough"], "Non-Color")
            tex_r.projection = "BOX"
            tex_r.projection_blend = 0.2
            nt.links.new(mp.outputs["Vector"], tex_r.inputs["Vector"])

            mr = nt.nodes.new("ShaderNodeMapRange")
            mr.location = (-60, -20)
            mr.inputs["To Min"].default_value = max(0.06, roughness - 0.16)
            mr.inputs["To Max"].default_value = min(0.95, roughness + 0.18)
            nt.links.new(tex_r.outputs["Color"], mr.inputs["Value"])
            nt.links.new(mr.outputs["Result"], bsdf.inputs["Roughness"])

        if "nor" in tex_maps:
            tex_n = nt.nodes.new("ShaderNodeTexImage")
            tex_n.location = (-350, -300)
            tex_n.image = load_image_cached(tex_maps["nor"], "Non-Color")
            tex_n.projection = "BOX"
            tex_n.projection_blend = 0.2
            nt.links.new(mp.outputs["Vector"], tex_n.inputs["Vector"])

            nmap = nt.nodes.new("ShaderNodeNormalMap")
            nmap.location = (-60, -300)
            nmap.inputs["Strength"].default_value = normal_strength
            nt.links.new(tex_n.outputs["Color"], nmap.inputs["Color"])
            nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

    return mat


def link_obj(obj, parent=None, mat=None, smooth=True):
    bpy.context.collection.objects.link(obj)
    if parent is not None:
        obj.parent = parent
    if mat is not None:
        if obj.data.materials:
            obj.data.materials[0] = mat
        else:
            obj.data.materials.append(mat)
    if smooth and obj.type == "MESH":
        for p in obj.data.polygons:
            p.use_smooth = True
    return obj


def add_box(name, size, loc=(0, 0, 0), rot=(0, 0, 0), bevel=0.0, parent=None, mat=None):
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    if bevel > 0.0:
        bmesh.ops.bevel(
            bm,
            geom=list(bm.edges),
            offset=bevel,
            segments=2,
            affect="EDGES",
            clamp_overlap=True,
        )
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(loc)
    obj.rotation_euler = Euler(rot, "XYZ")
    return link_obj(obj, parent=parent, mat=mat, smooth=bevel > 0.0)


def add_cylinder(name, radius1, radius2, depth, segs=28, loc=(0, 0, 0), rot=(0, 0, 0), parent=None, mat=None):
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
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(loc)
    obj.rotation_euler = Euler(rot, "XYZ")
    return link_obj(obj, parent=parent, mat=mat, smooth=True)


def add_torus(name, major_r, minor_r, major_seg=36, minor_seg=14, loc=(0, 0, 0), rot=(0, 0, 0), parent=None, mat=None):
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    verts_ring = []
    for i in range(major_seg):
        theta = 2.0 * math.pi * i / major_seg
        ct, st = math.cos(theta), math.sin(theta)
        ring = []
        for j in range(minor_seg):
            phi = 2.0 * math.pi * j / minor_seg
            cp, sp = math.cos(phi), math.sin(phi)
            r = major_r + minor_r * cp
            v = bm.verts.new((r * ct, r * st, minor_r * sp))
            ring.append(v)
        verts_ring.append(ring)
    for i in range(major_seg):
        r1 = verts_ring[i]
        r2 = verts_ring[(i + 1) % major_seg]
        for j in range(minor_seg):
            j2 = (j + 1) % minor_seg
            bm.faces.new((r1[j], r2[j], r2[j2], r1[j2]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(loc)
    obj.rotation_euler = Euler(rot, "XYZ")
    return link_obj(obj, parent=parent, mat=mat, smooth=True)


def add_tube_curve(name, points, radius=0.002, parent=None, mat=None):
    curve_data = bpy.data.curves.new(name=name, type="CURVE")
    curve_data.dimensions = "3D"
    curve_data.bevel_depth = radius
    curve_data.bevel_resolution = 4
    spline = curve_data.splines.new("POLY")
    spline.points.add(len(points) - 1)
    for idx, pt in enumerate(points):
        spline.points[idx].co = (pt[0], pt[1], pt[2], 1.0)
    obj = bpy.data.objects.new(name, curve_data)
    bpy.context.collection.objects.link(obj)
    if parent is not None:
        obj.parent = parent
    if mat is not None:
        obj.data.materials.append(mat)
    # Convert to mesh so GLB export is rock-solid
    bpy.context.view_layer.update()
    depsgraph = bpy.context.evaluated_depsgraph_get()
    eval_obj = obj.evaluated_get(depsgraph)
    mesh = bpy.data.meshes.new_from_object(eval_obj)
    mesh_obj = bpy.data.objects.new(name + "_mesh", mesh)
    bpy.data.objects.remove(obj, do_unlink=True)
    bpy.data.curves.remove(curve_data, do_unlink=True)
    return link_obj(mesh_obj, parent=parent, mat=mat, smooth=True)


def make_empty(name, loc=(0, 0, 0), rot=(0, 0, 0), parent=None):
    e = bpy.data.objects.new(name, None)
    e.location = Vector(loc)
    e.rotation_euler = Euler(rot, "XYZ")
    bpy.context.collection.objects.link(e)
    if parent is not None:
        e.parent = parent
    return e


def build_workbench_and_mat(root, mats):
    bench = make_empty("RepairBench_Assembly", (0, 0, 0), parent=root)
    # Wooden repair workbench top (Poly Haven wood_table_001)
    add_box("Workbench_Top", (1.35, 0.88, 0.04), loc=(0.0, 0.0, -0.02), bevel=0.005, parent=bench, mat=mats["wood_bench"])

    # Blue-slate ESD silicone soldering/repair mat (0.80 x 0.48 x 0.004 m)
    mat_z = 0.002
    add_box("ESD_Mat_Base", (0.80, 0.48, 0.004), loc=(0.0, 0.0, mat_z), bevel=0.0015, parent=bench, mat=mats["esd_mat"])

    # Raised perimeter lip on ESD mat
    lip_h = 0.0045
    lip_z = 0.0042
    add_box("ESD_Lip_Top", (0.80, 0.008, lip_h), loc=(0.0, 0.236, lip_z), bevel=0.001, parent=bench, mat=mats["esd_mat_lip"])
    add_box("ESD_Lip_Bot", (0.80, 0.008, lip_h), loc=(0.0, -0.236, lip_z), bevel=0.001, parent=bench, mat=mats["esd_mat_lip"])
    add_box("ESD_Lip_Left", (0.008, 0.48, lip_h), loc=(-0.396, 0.0, lip_z), bevel=0.001, parent=bench, mat=mats["esd_mat_lip"])
    add_box("ESD_Lip_Right", (0.008, 0.48, lip_h), loc=(0.396, 0.0, lip_z), bevel=0.001, parent=bench, mat=mats["esd_mat_lip"])

    # Top magnetic screw-tray dividers on back edge of mat
    for i in range(7):
        x_pos = -0.30 + i * 0.10
        add_box(f"ESD_Tray_Div_{i}", (0.004, 0.048, 0.0035), loc=(x_pos, 0.21, 0.0042), parent=bench, mat=mats["esd_mat_lip"])
    add_box("ESD_Tray_BackBar", (0.78, 0.004, 0.0035), loc=(0.0, 0.186, 0.0042), parent=bench, mat=mats["esd_mat_lip"])

    # Subtle ruler tick marks along front edge
    for i in range(31):
        x_pos = -0.30 + i * 0.02
        h = 0.012 if i % 5 == 0 else 0.006
        add_box(f"ESD_Ruler_{i}", (0.0012, h, 0.0005), loc=(x_pos, -0.218, 0.0042), parent=bench, mat=mats["white_mark"])

    # ESD grounding snap + coiled cord on far left corner
    add_cylinder("ESD_Ground_Snap", 0.007, 0.007, 0.004, segs=20, loc=(-0.37, 0.21, 0.006), parent=bench, mat=mats["brass"])
    return bench


def build_tool_1_micro_soldering_iron(root, mats):
    """1. Micro-Soldering Iron (USB-C / battery portable) — Back-Left"""
    g = make_empty("Tool01_MicroSolderingIron", (-0.25, 0.09, 0.014), rot=(0, 0, -0.18), parent=root)

    # Main anodized aluminum cylindrical body along X
    add_cylinder("Iron_Body", 0.0095, 0.0095, 0.115, segs=28, loc=(0.0, 0.0, 0.0), rot=(0, math.pi / 2, 0), parent=g, mat=mats["anodized_slate"])
    # Rubberized textured grip sleeve near front
    add_cylinder("Iron_Grip", 0.0108, 0.0105, 0.042, segs=28, loc=(0.032, 0.0, 0.0), rot=(0, math.pi / 2, 0), parent=g, mat=mats["rubber_black"])
    # Grip knurl rings
    for i in range(6):
        add_torus(f"Iron_GripRing_{i}", 0.0107, 0.0008, major_seg=24, minor_seg=8, loc=(0.016 + i * 0.0065, 0, 0), rot=(0, math.pi / 2, 0), parent=g, mat=mats["anodized_dark"])

    # Recessed OLED screen + bezel on top
    add_box("Iron_OLED_Bezel", (0.034, 0.010, 0.003), loc=(-0.012, 0.0, 0.0092), bevel=0.0006, parent=g, mat=mats["anodized_dark"])
    add_box("Iron_OLED_Screen", (0.028, 0.0075, 0.0012), loc=(-0.012, 0.0, 0.0106), parent=g, mat=mats["emissive_cyan"])
    # Two micro adjustment buttons (+ / -)
    add_cylinder("Iron_Btn_Plus", 0.0024, 0.0024, 0.0025, segs=16, loc=(-0.036, 0.0, 0.010), parent=g, mat=mats["titanium"])
    add_cylinder("Iron_Btn_Minus", 0.0024, 0.0024, 0.0025, segs=16, loc=(-0.043, 0.0, 0.010), parent=g, mat=mats["titanium"])

    # Brass locking collet & heat-dissipation collar
    add_cylinder("Iron_Collet", 0.0075, 0.0062, 0.016, segs=24, loc=(0.064, 0.0, 0.0), rot=(0, math.pi / 2, 0), parent=g, mat=mats["brass"])
    add_cylinder("Iron_Shaft", 0.0032, 0.0028, 0.046, segs=20, loc=(0.094, 0.0, 0.0), rot=(0, math.pi / 2, 0), parent=g, mat=mats["steel_brushed"])
    # Conical fine tip with heated amber-glowing tip
    add_cylinder("Iron_Tip", 0.0028, 0.0004, 0.016, segs=20, loc=(0.124, 0.0, 0.0), rot=(0, math.pi / 2, 0), parent=g, mat=mats["copper_heated"])
    add_cylinder("Iron_TipGlow", 0.0010, 0.0003, 0.004, segs=16, loc=(0.131, 0.0, 0.0), rot=(0, math.pi / 2, 0), parent=g, mat=mats["emissive_amber"])

    # Rear USB-C cap + port + short USB-C power cable
    add_cylinder("Iron_RearCap", 0.0092, 0.0088, 0.010, segs=24, loc=(-0.062, 0.0, 0.0), rot=(0, math.pi / 2, 0), parent=g, mat=mats["anodized_dark"])
    add_box("Iron_USBC_Plug", (0.018, 0.010, 0.0065), loc=(-0.076, 0.0, 0.0), bevel=0.0012, parent=g, mat=mats["rubber_black"])
    add_tube_curve(
        "Iron_USBC_Cable",
        [
            (-0.084, 0.0, 0.0),
            (-0.105, 0.012, -0.006),
            (-0.118, 0.042, -0.008),
            (-0.095, 0.062, -0.008),
            (-0.065, 0.055, -0.008),
        ],
        radius=0.0022,
        parent=g,
        mat=mats["rubber_black"],
    )

    # Mini brass solder stand / brass wool cup sitting right beside the tip
    stand = make_empty("Iron_Stand", (0.095, 0.044, -0.006), parent=g)
    add_cylinder("Iron_Stand_Base", 0.019, 0.017, 0.012, segs=24, loc=(0, 0, 0), parent=stand, mat=mats["anodized_dark"])
    add_cylinder("Iron_Stand_Wool", 0.014, 0.013, 0.006, segs=20, loc=(0, 0, 0.006), parent=stand, mat=mats["brass"])
    return g


def build_tool_2_titanium_spudger(root, mats):
    """2. Titanium Spudger (pry/bypass tool) — Front-Left"""
    g = make_empty("Tool02_TitaniumSpudger", (-0.235, -0.105, 0.0085), rot=(0, 0, 0.18), parent=root)

    # Central machined grade-5 titanium hexagonal-profile bar
    add_cylinder("Spudger_Shaft", 0.0046, 0.0046, 0.115, segs=6, loc=(0.0, 0.0, 0.0), rot=(0, math.pi / 2, 0), parent=g, mat=mats["titanium"])
    # Milled grip flutes / weight-reduction slots
    for i in range(4):
        add_box(f"Spudger_Slot_{i}", (0.014, 0.0094, 0.0022), loc=(-0.030 + i * 0.020, 0, 0.0032), bevel=0.0004, parent=g, mat=mats["anodized_dark"])

    # Flat beveled pry/chisel blade on right end (+X)
    add_box("Spudger_PryNeck", (0.022, 0.0075, 0.0038), loc=(0.067, 0, 0), bevel=0.0007, parent=g, mat=mats["titanium"])
    add_box("Spudger_PryBlade", (0.026, 0.0115, 0.0018), loc=(0.088, 0, -0.0005), rot=(0, 0.06, 0), bevel=0.0005, parent=g, mat=mats["titanium_anodized"])

    # Tapered bypass pick / curved hook on left end (-X)
    add_cylinder("Spudger_PickTaper", 0.0042, 0.0014, 0.032, segs=16, loc=(-0.072, 0, 0), rot=(0, math.pi / 2, 0), parent=g, mat=mats["titanium_anodized"])
    add_cylinder("Spudger_PickTip", 0.0014, 0.0005, 0.012, segs=12, loc=(-0.091, 0.003, 0), rot=(0, math.pi / 2, 0.45), parent=g, mat=mats["titanium_anodized"])

    # Heat-treated lanyard hole ring
    add_torus("Spudger_Collar", 0.0052, 0.0010, major_seg=20, minor_seg=8, loc=(0.054, 0, 0), rot=(0, math.pi / 2, 0), parent=g, mat=mats["brass"])
    return g


def build_tool_3_capacitor_taser(root, mats):
    """3. Improvised Capacitor Taser (non-lethal close-range stun) — Back-Center-Left"""
    g = make_empty("Tool03_CapacitorTaser", (-0.06, 0.085, 0.019), rot=(0, 0, -0.10), parent=root)

    # Rugged polycarbonate housing
    add_box("Taser_Body", (0.098, 0.044, 0.028), loc=(0.0, 0.0, 0.0), bevel=0.0035, parent=g, mat=mats["polymer_charcoal"])
    # Black electrical tape grip wraps (Harare bench-improvised detail)
    for x_wrap in (-0.022, -0.006, 0.010):
        add_box(f"Taser_Tape_{x_wrap:.3f}", (0.011, 0.0462, 0.0295), loc=(x_wrap, 0, 0), bevel=0.0012, parent=g, mat=mats["rubber_black"])

    # Yellow/amber hazard collar near front emitter
    add_box("Taser_HazardCollar", (0.010, 0.0455, 0.0292), loc=(0.038, 0, 0), bevel=0.001, parent=g, mat=mats["hazard_yellow"])

    # Two large exposed high-voltage electrolytic capacitors mounted along top-side
    for idx, y_off in enumerate((-0.026, 0.026)):
        cap_name = f"Taser_Cap_{idx}"
        add_cylinder(cap_name, 0.0095, 0.0095, 0.046, segs=24, loc=(0.010, y_off, 0.002), rot=(0, math.pi / 2, 0), parent=g, mat=mats["capacitor_blue"])
        add_cylinder(f"{cap_name}_Top", 0.0092, 0.0092, 0.003, segs=24, loc=(0.034, y_off, 0.002), rot=(0, math.pi / 2, 0), parent=g, mat=mats["steel_brushed"])
        # Zip-tie / copper strap
        add_torus(f"{cap_name}_Strap", 0.0099, 0.0012, major_seg=20, minor_seg=8, loc=(0.006, y_off, 0.002), rot=(0, math.pi / 2, 0), parent=g, mat=mats["rubber_black"])

    # Front ceramic insulators & dual copper-steel stun prongs
    for idx, y_off in enumerate((-0.011, 0.011)):
        add_cylinder(f"Taser_Insulator_{idx}", 0.0055, 0.0045, 0.010, segs=18, loc=(0.053, y_off, 0.002), rot=(0, math.pi / 2, 0), parent=g, mat=mats["ceramic_white"])
        add_cylinder(f"Taser_Prong_{idx}", 0.0026, 0.0016, 0.024, segs=16, loc=(0.068, y_off, 0.002), rot=(0, math.pi / 2, 0), parent=g, mat=mats["copper_bright"])

    # Subtle electric arc filament glowing between prongs
    add_tube_curve(
        "Taser_Arc",
        [
            (0.078, -0.010, 0.002),
            (0.081, -0.004, 0.004),
            (0.079, 0.003, 0.001),
            (0.078, 0.010, 0.002),
        ],
        radius=0.0009,
        parent=g,
        mat=mats["emissive_arc"],
    )

    # Red momentary trigger button + 3-LED charge bar on top
    add_cylinder("Taser_Trigger", 0.0065, 0.0060, 0.005, segs=20, loc=(-0.032, 0.0, 0.0155), parent=g, mat=mats["accent_red"])
    for idx, (x_led, led_mat) in enumerate(
        [(-0.014, mats["emissive_green"]), (-0.006, mats["emissive_green"]), (0.002, mats["emissive_amber"])]
    ):
        add_box(f"Taser_LED_{idx}", (0.0045, 0.0032, 0.002), loc=(x_led, 0.0, 0.015), parent=g, mat=led_mat)

    return g


def build_tool_4_rfid_skimmer(root, mats):
    """4. RFID Skimmer (badge cloning) — Front-Center-Left"""
    g = make_empty("Tool04_RFIDSkimmer", (-0.06, -0.10, 0.012), rot=(0, 0, 0.08), parent=root)

    # Compact handheld chassis
    add_box("RFID_Body", (0.095, 0.056, 0.016), loc=(0.0, 0.0, 0.0), bevel=0.003, parent=g, mat=mats["anodized_dark"])
    # Smoked acrylic window exposing spiral copper RFID coil on right half
    add_box("RFID_CoilWell", (0.042, 0.044, 0.004), loc=(0.022, 0.0, 0.0068), bevel=0.0008, parent=g, mat=mats["pcb_green"])
    # Concentric rectangular copper PCB antenna traces
    for k in range(4):
        sx = 0.036 - k * 0.006
        sy = 0.038 - k * 0.006
        add_box(f"RFID_CoilT_{k}", (sx, 0.0014, 0.0008), loc=(0.022, sy / 2, 0.0091), parent=g, mat=mats["copper_bright"])
        add_box(f"RFID_CoilB_{k}", (sx, 0.0014, 0.0008), loc=(0.022, -sy / 2, 0.0091), parent=g, mat=mats["copper_bright"])
        add_box(f"RFID_CoilL_{k}", (0.0014, sy, 0.0008), loc=(0.022 - sx / 2, 0.0, 0.0091), parent=g, mat=mats["copper_bright"])
        add_box(f"RFID_CoilR_{k}", (0.0014, sy, 0.0008), loc=(0.022 + sx / 2, 0.0, 0.0091), parent=g, mat=mats["copper_bright"])
    # Clear acrylic cover plate
    add_box("RFID_Acrylic", (0.044, 0.046, 0.0015), loc=(0.022, 0.0, 0.010), bevel=0.0004, parent=g, mat=mats["clear_polycarb"])

    # Left half: monochrome green backlit LCD + 3 buttons + status LEDs
    add_box("RFID_ScreenBezel", (0.036, 0.024, 0.002), loc=(-0.024, 0.009, 0.0085), bevel=0.0006, parent=g, mat=mats["rubber_black"])
    add_box("RFID_Screen", (0.031, 0.019, 0.0012), loc=(-0.024, 0.009, 0.0095), parent=g, mat=mats["emissive_green"])
    for idx, x_b in enumerate((-0.034, -0.024, -0.014)):
        add_cylinder(f"RFID_Btn_{idx}", 0.0036, 0.0036, 0.0025, segs=16, loc=(x_b, -0.015, 0.0088), parent=g, mat=mats["titanium"])
    add_cylinder("RFID_LED_Clone", 0.0018, 0.0018, 0.002, segs=12, loc=(-0.006, 0.022, 0.0088), parent=g, mat=mats["emissive_cyan"])

    # Cloned security badge card tucked next to/under the RFID antenna edge
    badge = make_empty("RFID_TargetBadge", (0.044, -0.036, -0.007), rot=(0, 0, -0.28), parent=g)
    add_box("Badge_Card", (0.085, 0.054, 0.0014), loc=(0, 0, 0), bevel=0.0004, parent=badge, mat=mats["ceramic_white"])
    add_box("Badge_Stripe", (0.085, 0.010, 0.0016), loc=(0, 0.014, 0.0001), parent=badge, mat=mats["accent_red"])
    add_box("Badge_Chip", (0.012, 0.010, 0.0017), loc=(-0.024, -0.004, 0.0001), parent=badge, mat=mats["brass"])
    return g


def build_tool_5_induction_cloner(root, mats):
    """5. Induction Cloner (keycard/transponder) — Back-Center-Right"""
    g = make_empty("Tool05_InductionCloner", (0.125, 0.095, 0.016), rot=(0, 0, -0.22), parent=root)

    # Handheld gunmetal/olive body
    add_box("Cloner_Body", (0.092, 0.048, 0.024), loc=(-0.012, 0.0, 0.0), bevel=0.0035, parent=g, mat=mats["gunmetal_olive"])
    # Knurled battery cap at rear
    add_cylinder("Cloner_BattCap", 0.011, 0.011, 0.014, segs=20, loc=(-0.064, 0.0, 0.0), rot=(0, math.pi / 2, 0), parent=g, mat=mats["anodized_dark"])

    # Prominent circular ferrite-core copper induction loop ring protruding from nose
    add_box("Cloner_Neck", (0.020, 0.020, 0.012), loc=(0.042, 0.0, 0.0), bevel=0.002, parent=g, mat=mats["anodized_dark"])
    add_torus("Cloner_FerriteCore", 0.024, 0.0042, major_seg=32, minor_seg=14, loc=(0.072, 0.0, 0.0), parent=g, mat=mats["rubber_black"])
    # Copper induction wire wrapped around ferrite ring
    for i in range(18):
        ang = 2.0 * math.pi * i / 18.0
        cx = 0.072 + 0.024 * math.cos(ang)
        cy = 0.024 * math.sin(ang)
        add_torus(
            f"Cloner_CopperTurn_{i}",
            0.0052,
            0.0012,
            major_seg=14,
            minor_seg=8,
            loc=(cx, cy, 0.0),
            rot=(math.pi / 2, 0.0, ang),
            parent=g,
            mat=mats["copper_bright"],
        )

    # Top rotary frequency dial (125kHz / 13.56MHz) + OLED readout
    add_cylinder("Cloner_Dial", 0.010, 0.009, 0.006, segs=22, loc=(0.014, 0.0, 0.0145), parent=g, mat=mats["brass"])
    add_box("Cloner_DialPointer", (0.008, 0.002, 0.0015), loc=(0.017, 0.0, 0.018), parent=g, mat=mats["ceramic_white"])
    add_box("Cloner_OLED", (0.032, 0.018, 0.0015), loc=(-0.022, 0.0, 0.0125), parent=g, mat=mats["emissive_amber"])
    add_cylinder("Cloner_LED", 0.0022, 0.0022, 0.002, segs=12, loc=(0.030, 0.014, 0.0125), parent=g, mat=mats["emissive_green"])
    return g


def build_tool_6_emp_coil(root, mats):
    """6. Hood-Mounted EMP Coil (vehicle/electronics shorting) — Back-Right"""
    g = make_empty("Tool06_HoodEMPCoil", (0.295, 0.085, 0.012), rot=(0, 0, 0.15), parent=root)

    # Heavy circular dark-steel magnetic mounting chassis
    add_cylinder("EMP_BasePlate", 0.056, 0.058, 0.014, segs=36, loc=(0, 0, 0.007), parent=g, mat=mats["steel_dark"])
    # 4 rubberized neodymium magnet feet around rim
    for i in range(4):
        ang = math.pi / 4 + i * math.pi / 2
        fx = 0.048 * math.cos(ang)
        fy = 0.048 * math.sin(ang)
        add_cylinder(f"EMP_MagFoot_{i}", 0.010, 0.011, 0.008, segs=18, loc=(fx, fy, -0.002), parent=g, mat=mats["rubber_black"])

    # Dense concentric stacked copper magnet-wire coil windings
    for layer in range(3):
        z_l = 0.016 + layer * 0.0068
        for ring in range(5):
            r_maj = 0.019 + ring * 0.0072
            add_torus(
                f"EMP_CopperCoil_L{layer}_R{ring}",
                r_maj,
                0.0034,
                major_seg=36,
                minor_seg=10,
                loc=(0, 0, z_l),
                parent=g,
                mat=mats["copper_bright"],
            )

    # Center ferrite flux concentrator core + top retaining cross-bracket
    add_cylinder("EMP_CenterCore", 0.013, 0.013, 0.034, segs=24, loc=(0, 0, 0.022), parent=g, mat=mats["anodized_dark"])
    add_box("EMP_CrossBar1", (0.105, 0.009, 0.004), loc=(0, 0, 0.037), bevel=0.001, parent=g, mat=mats["steel_brushed"])
    add_box("EMP_CrossBar2", (0.009, 0.105, 0.004), loc=(0, 0, 0.037), bevel=0.001, parent=g, mat=mats["steel_brushed"])
    add_cylinder("EMP_CenterBolt", 0.0055, 0.0055, 0.005, segs=6, loc=(0, 0, 0.0405), parent=g, mat=mats["brass"])

    # Potted HV discharge trigger brick linked by braided lead cables
    trig = make_empty("EMP_TriggerBrick", (-0.018, -0.092, 0.010), rot=(0, 0, -0.35), parent=g)
    add_box("EMP_TrigBox", (0.056, 0.034, 0.020), loc=(0, 0, 0), bevel=0.0025, parent=trig, mat=mats["polymer_charcoal"])
    add_box("EMP_TrigStripe", (0.056, 0.008, 0.0205), loc=(0, -0.010, 0), bevel=0.0005, parent=trig, mat=mats["hazard_yellow"])
    add_cylinder("EMP_ToggleGuard", 0.0055, 0.0055, 0.008, segs=16, loc=(0.014, 0.004, 0.013), parent=trig, mat=mats["accent_red"])
    add_cylinder("EMP_ArmedLED", 0.0026, 0.0026, 0.003, segs=12, loc=(-0.016, 0.004, 0.011), parent=trig, mat=mats["emissive_amber"])

    # Heavy red + black discharge leads from coil to trigger brick
    add_tube_curve(
        "EMP_Lead_Pos",
        [(0.012, -0.050, 0.016), (0.015, -0.066, 0.012), (0.005, -0.080, 0.010)],
        radius=0.0026,
        parent=g,
        mat=mats["accent_red"],
    )
    add_tube_curve(
        "EMP_Lead_Neg",
        [(-0.012, -0.050, 0.016), (-0.024, -0.068, 0.012), (-0.022, -0.082, 0.010)],
        radius=0.0026,
        parent=g,
        mat=mats["rubber_black"],
    )
    return g


def build_tool_7_diesel_sabotage_kit(root, mats):
    """7. Diesel Sabotage Kit (sugar/water-injector & fuel valve wrench for M12/LOC-08) — Front-Right"""
    g = make_empty("Tool07_DieselSabotageKit", (0.165, -0.105, 0.012), rot=(0, 0, 0.05), parent=root)

    # --- A. Heavy-Duty Sugar/Water Fuel Injector Syringe ---
    inj = make_empty("Sabotage_Injector", (-0.035, 0.022, 0.008), rot=(0, 0, -0.12), parent=g)
    # Clear polycarbonate barrel
    add_cylinder("Inj_Barrel", 0.0145, 0.0145, 0.105, segs=28, loc=(0.0, 0.0, 0.0), rot=(0, math.pi / 2, 0), parent=inj, mat=mats["clear_polycarb"])
    # Granulated sugar/water slurry compound inside barrel
    add_cylinder("Inj_SugarSlurry", 0.0122, 0.0122, 0.068, segs=24, loc=(0.012, 0.0, 0.0), rot=(0, math.pi / 2, 0), parent=inj, mat=mats["sugar_slurry"])
    # Rubber piston seal
    add_cylinder("Inj_Piston", 0.0132, 0.0132, 0.010, segs=24, loc=(-0.025, 0.0, 0.0), rot=(0, math.pi / 2, 0), parent=inj, mat=mats["rubber_black"])
    # Stainless plunger rod + T-handle
    add_cylinder("Inj_PlungerRod", 0.0038, 0.0038, 0.065, segs=16, loc=(-0.060, 0.0, 0.0), rot=(0, math.pi / 2, 0), parent=inj, mat=mats["steel_brushed"])
    add_box("Inj_THandle", (0.009, 0.044, 0.010), loc=(-0.092, 0.0, 0.0), bevel=0.002, parent=inj, mat=mats["anodized_dark"])
    # Finger flange collar
    add_box("Inj_Flange", (0.005, 0.046, 0.030), loc=(-0.052, 0.0, 0.0), bevel=0.0015, parent=inj, mat=mats["steel_dark"])
    # Brass injector nozzle & barbed fitting + flexible transfer hose
    add_cylinder("Inj_BrassCollar", 0.0142, 0.0075, 0.014, segs=24, loc=(0.058, 0.0, 0.0), rot=(0, math.pi / 2, 0), parent=inj, mat=mats["brass"])
    add_cylinder("Inj_Nozzle", 0.0042, 0.0032, 0.018, segs=16, loc=(0.072, 0.0, 0.0), rot=(0, math.pi / 2, 0), parent=inj, mat=mats["brass"])
    add_tube_curve(
        "Inj_FuelHose",
        [
            (0.080, 0.0, 0.0),
            (0.105, -0.008, -0.004),
            (0.122, -0.032, -0.008),
            (0.108, -0.055, -0.008),
        ],
        radius=0.0036,
        parent=inj,
        mat=mats["clear_polycarb"],
    )

    # --- B. Forged Fuel-Valve Combination Wrench (M12/LOC-08 60kVA Genset Manifold) ---
    wr = make_empty("Sabotage_FuelValveWrench", (-0.010, -0.050, -0.002), rot=(0, 0, 0.10), parent=g)
    # Forged weathered steel beam
    add_box("Wrench_Beam", (0.145, 0.016, 0.007), loc=(0.0, 0.0, 0.0), bevel=0.0018, parent=wr, mat=mats["steel_weathered"])
    # Red dipped-rubber grip sleeve in middle
    add_box("Wrench_Grip", (0.068, 0.020, 0.010), loc=(-0.005, 0.0, 0.0), bevel=0.0025, parent=wr, mat=mats["accent_red"])
    # Open-end U-jaw on right end (+X)
    add_box("Wrench_JawBase", (0.020, 0.034, 0.0085), loc=(0.078, 0.0, 0.0), bevel=0.002, parent=wr, mat=mats["steel_weathered"])
    add_box("Wrench_JawTop", (0.022, 0.010, 0.0085), loc=(0.094, 0.012, 0.0), bevel=0.0018, parent=wr, mat=mats["steel_weathered"])
    add_box("Wrench_JawBot", (0.022, 0.010, 0.0085), loc=(0.094, -0.012, 0.0), bevel=0.0018, parent=wr, mat=mats["steel_weathered"])
    # Box-end ring on left end (-X)
    add_torus("Wrench_BoxRing", 0.014, 0.0046, major_seg=24, minor_seg=10, loc=(-0.082, 0.0, 0.0), parent=wr, mat=mats["steel_weathered"])

    # --- C. Sealed Sabotage Compound Canister (Sugar/Contaminant Tin) ---
    can = make_empty("Sabotage_Canister", (0.125, -0.030, 0.014), parent=g)
    add_cylinder("Can_Body", 0.020, 0.020, 0.040, segs=24, loc=(0, 0, 0), parent=can, mat=mats["steel_brushed"])
    add_cylinder("Can_LabelBand", 0.0204, 0.0204, 0.018, segs=24, loc=(0, 0, 0), parent=can, mat=mats["hazard_yellow"])
    add_cylinder("Can_Cap", 0.021, 0.021, 0.008, segs=24, loc=(0, 0, 0.022), parent=can, mat=mats["accent_red"])
    return g


def setup_lighting_and_camera(hdri_path: str):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 16
    scene.cycles.use_denoising = False
    scene.render.resolution_x = 960
    scene.render.resolution_y = 540
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"

    # Filmic color management
    scene.view_settings.view_transform = "Filmic"
    scene.view_settings.look = "Medium High Contrast"
    scene.view_settings.exposure = -0.45

    # World HDRI with required MANUAL sampling & 128 resolution
    world = bpy.data.worlds.get("World") or bpy.data.worlds.new("World")
    scene.world = world
    world.use_nodes = True
    world.cycles.sampling_method = "MANUAL"
    world.cycles.sample_map_resolution = 128

    nt = world.node_tree
    nt.nodes.clear()
    out_w = nt.nodes.new("ShaderNodeOutputWorld")
    bg = nt.nodes.new("ShaderNodeBackground")
    bg.inputs["Strength"].default_value = 0.48
    env = nt.nodes.new("ShaderNodeTexEnvironment")
    env.image = load_image_cached(hdri_path, "Linear")
    nt.links.new(env.outputs["Color"], bg.inputs["Color"])
    nt.links.new(bg.outputs["Background"], out_w.inputs["Surface"])

    # Warm overhead Harare repair-bench task lamp (key) + cool rim/fill
    key_data = bpy.data.lights.new("Bench_KeyLamp", type="AREA")
    key_data.energy = 44.0
    key_data.color = (1.0, 0.94, 0.85)
    key_data.shape = "RECTANGLE"
    key_data.size = 0.65
    key_data.size_y = 0.35
    key_obj = bpy.data.objects.new("Bench_KeyLamp", key_data)
    key_obj.location = (-0.22, -0.30, 0.72)
    key_obj.rotation_euler = Euler((0.42, -0.25, 0.0), "XYZ")
    bpy.context.collection.objects.link(key_obj)

    fill_data = bpy.data.lights.new("Bench_CoolRim", type="AREA")
    fill_data.energy = 20.0
    fill_data.color = (0.76, 0.88, 1.0)
    fill_data.shape = "RECTANGLE"
    fill_data.size = 0.55
    fill_data.size_y = 0.30
    fill_obj = bpy.data.objects.new("Bench_CoolRim", fill_data)
    fill_obj.location = (0.48, 0.38, 0.55)
    fill_obj.rotation_euler = Euler((-0.65, 0.55, 0.0), "XYZ")
    bpy.context.collection.objects.link(fill_obj)

    # Elevated 3/4 hero camera framing the entire ESD repair mat cleanly
    cam_data = bpy.data.cameras.new("HeroCam")
    cam_data.lens = 42.0
    cam_data.clip_start = 0.02
    cam_data.clip_end = 50.0
    cam_obj = bpy.data.objects.new("HeroCam", cam_data)
    cam_obj.location = (0.01, -0.68, 0.74)
    direction = Vector((0.01, 0.005, 0.01)) - cam_obj.location
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    bpy.context.collection.objects.link(cam_obj)
    scene.camera = cam_obj


def main():
    args = parse_args()
    os.makedirs(os.path.dirname(args.glb), exist_ok=True)
    os.makedirs(os.path.dirname(args.preview), exist_ok=True)

    # Clear default scene
    bpy.ops.wm.read_factory_settings(use_empty=True)

    # Fetch real Poly Haven CC0 1K PBR textures & HDRI
    print("[WPN-05] Fetching Poly Haven CC0 1K PBR maps & HDRI...")
    tex_wood = fetch_polyhaven_texture_1k("wood_table_001", args.cache)
    tex_metal = fetch_polyhaven_texture_1k("metal_plate_02", args.cache)
    tex_rust = fetch_polyhaven_texture_1k("rusty_metal_02", args.cache)
    tex_rubber = fetch_polyhaven_texture_1k("rubber_tiles", args.cache)
    hdri_path = fetch_polyhaven_hdri_1k("studio_small_08", args.cache)

    # Build PBR material library
    mats = {
        "wood_bench": make_pbr_mat("Mat_WoodBench", tex_wood, base_color=(0.24, 0.16, 0.10, 1.0), tint_factor=0.18, roughness=0.58, normal_strength=0.65, uv_scale=(1.4, 1.4, 1.4)),
        "esd_mat": make_pbr_mat("Mat_ESDMat", tex_rubber, base_color=(0.025, 0.105, 0.155, 1.0), tint_factor=0.84, roughness=0.68, normal_strength=0.22, uv_scale=(4.0, 4.0, 4.0)),
        "esd_mat_lip": make_pbr_mat("Mat_ESDMatLip", tex_rubber, base_color=(0.018, 0.075, 0.115, 1.0), tint_factor=0.86, roughness=0.62, normal_strength=0.18, uv_scale=(4.0, 4.0, 4.0)),
        "white_mark": make_pbr_mat("Mat_WhiteMark", base_color=(0.82, 0.88, 0.90, 1.0), roughness=0.5),
        "anodized_slate": make_pbr_mat("Mat_AnodizedSlate", tex_metal, base_color=(0.16, 0.20, 0.24, 1.0), tint_factor=0.65, metallic=0.88, roughness=0.32, normal_strength=0.25, uv_scale=(5.0, 5.0, 5.0)),
        "anodized_dark": make_pbr_mat("Mat_AnodizedDark", tex_metal, base_color=(0.08, 0.09, 0.10, 1.0), tint_factor=0.75, metallic=0.82, roughness=0.38, normal_strength=0.20, uv_scale=(6.0, 6.0, 6.0)),
        "titanium": make_pbr_mat("Mat_Titanium", tex_metal, base_color=(0.64, 0.66, 0.69, 1.0), tint_factor=0.55, metallic=0.95, roughness=0.26, normal_strength=0.22, uv_scale=(6.0, 6.0, 6.0)),
        "titanium_anodized": make_pbr_mat("Mat_TitaniumHeat", tex_metal, base_color=(0.40, 0.46, 0.66, 1.0), tint_factor=0.62, metallic=0.96, roughness=0.22, normal_strength=0.18, uv_scale=(6.0, 6.0, 6.0)),
        "steel_brushed": make_pbr_mat("Mat_SteelBrushed", tex_metal, base_color=(0.72, 0.74, 0.76, 1.0), tint_factor=0.45, metallic=0.96, roughness=0.24, normal_strength=0.30, uv_scale=(6.0, 6.0, 6.0)),
        "steel_dark": make_pbr_mat("Mat_SteelDark", tex_metal, base_color=(0.14, 0.15, 0.16, 1.0), tint_factor=0.55, metallic=0.88, roughness=0.42, normal_strength=0.45, uv_scale=(5.0, 5.0, 5.0)),
        "steel_weathered": make_pbr_mat("Mat_SteelWeathered", tex_rust, base_color=(0.34, 0.33, 0.31, 1.0), tint_factor=0.42, metallic=0.85, roughness=0.46, normal_strength=0.55, uv_scale=(4.0, 4.0, 4.0)),
        "brass": make_pbr_mat("Mat_Brass", tex_metal, base_color=(0.82, 0.62, 0.22, 1.0), tint_factor=0.70, metallic=0.95, roughness=0.26, normal_strength=0.20, uv_scale=(5.0, 5.0, 5.0)),
        "copper_bright": make_pbr_mat("Mat_CopperBright", tex_metal, base_color=(0.86, 0.40, 0.18, 1.0), tint_factor=0.72, metallic=0.97, roughness=0.22, normal_strength=0.18, uv_scale=(6.0, 6.0, 6.0)),
        "copper_heated": make_pbr_mat("Mat_CopperHeated", tex_metal, base_color=(0.70, 0.36, 0.24, 1.0), tint_factor=0.65, metallic=0.92, roughness=0.30, normal_strength=0.20, uv_scale=(6.0, 6.0, 6.0)),
        "rubber_black": make_pbr_mat("Mat_RubberBlack", tex_rubber, base_color=(0.05, 0.05, 0.055, 1.0), tint_factor=0.80, roughness=0.74, normal_strength=0.35, uv_scale=(6.0, 6.0, 6.0)),
        "polymer_charcoal": make_pbr_mat("Mat_PolymerCharcoal", tex_rubber, base_color=(0.11, 0.12, 0.13, 1.0), tint_factor=0.75, roughness=0.52, normal_strength=0.25, uv_scale=(5.0, 5.0, 5.0)),
        "gunmetal_olive": make_pbr_mat("Mat_GunmetalOlive", tex_metal, base_color=(0.18, 0.22, 0.17, 1.0), tint_factor=0.72, metallic=0.55, roughness=0.44, normal_strength=0.28, uv_scale=(5.0, 5.0, 5.0)),
        "capacitor_blue": make_pbr_mat("Mat_CapacitorBlue", base_color=(0.06, 0.22, 0.62, 1.0), metallic=0.15, roughness=0.25, clearcoat=0.6),
        "hazard_yellow": make_pbr_mat("Mat_HazardYellow", base_color=(0.92, 0.68, 0.04, 1.0), roughness=0.38),
        "accent_red": make_pbr_mat("Mat_AccentRed", base_color=(0.76, 0.08, 0.06, 1.0), roughness=0.34),
        "ceramic_white": make_pbr_mat("Mat_CeramicWhite", base_color=(0.90, 0.89, 0.86, 1.0), roughness=0.28, clearcoat=0.3),
        "pcb_green": make_pbr_mat("Mat_PCBGreen", base_color=(0.04, 0.28, 0.12, 1.0), roughness=0.32, clearcoat=0.4),
        "clear_polycarb": make_pbr_mat("Mat_ClearPolycarb", base_color=(0.88, 0.94, 0.96, 1.0), roughness=0.08, transmission=0.82, ior=1.49),
        "sugar_slurry": make_pbr_mat("Mat_SugarSlurry", base_color=(0.86, 0.78, 0.56, 1.0), roughness=0.45),
        "emissive_cyan": make_pbr_mat("Mat_EmissiveCyan", base_color=(0.1, 0.85, 1.0, 1.0), roughness=0.2, emission_color=(0.1, 0.9, 1.0, 1.0), emission_strength=4.5),
        "emissive_green": make_pbr_mat("Mat_EmissiveGreen", base_color=(0.1, 0.92, 0.35, 1.0), roughness=0.2, emission_color=(0.1, 0.95, 0.35, 1.0), emission_strength=3.8),
        "emissive_amber": make_pbr_mat("Mat_EmissiveAmber", base_color=(1.0, 0.55, 0.06, 1.0), roughness=0.2, emission_color=(1.0, 0.52, 0.05, 1.0), emission_strength=5.5),
        "emissive_arc": make_pbr_mat("Mat_EmissiveArc", base_color=(0.45, 0.85, 1.0, 1.0), roughness=0.1, emission_color=(0.45, 0.88, 1.0, 1.0), emission_strength=14.0),
    }

    root = make_empty("WPN05_BenchTechToolkit_Root", (0, 0, 0))
    build_workbench_and_mat(root, mats)
    build_tool_1_micro_soldering_iron(root, mats)
    build_tool_2_titanium_spudger(root, mats)
    build_tool_3_capacitor_taser(root, mats)
    build_tool_4_rfid_skimmer(root, mats)
    build_tool_5_induction_cloner(root, mats)
    build_tool_6_emp_coil(root, mats)
    build_tool_7_diesel_sabotage_kit(root, mats)

    setup_lighting_and_camera(hdri_path)

    # Export GLB (all meshes & PBR textures packed)
    print(f"[WPN-05] Exporting GLB -> {args.glb}")
    bpy.ops.export_scene.gltf(
        filepath=args.glb,
        export_format="GLB",
        export_materials="EXPORT",
        export_texcoords=True,
        export_normals=True,
        export_yup=True,
    )

    # Render Cycles preview (960x540, 16 samples, no denoising, manual world sampling 128)
    print(f"[WPN-05] Rendering preview -> {args.preview}")
    bpy.context.scene.render.filepath = args.preview
    bpy.ops.render.render(write_still=True)
    print("[WPN-05] Done.")


if __name__ == "__main__":
    main()
