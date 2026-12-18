#!/usr/bin/env python3
"""
LOC-07: Avondale Shopping Centre & Flea Market Plaza (Harare, Zimbabwe)
Photorealistic Blender 3.4.1 PBR & Photogrammetry Builder
- Uses real architectural references from Avondale Shopping Centre Harare
  (ribbed silver metal fascia, shaded stucco colonnade, black-and-white painted
  concrete curbs, glazed shopfronts, signage lightboxes, angled parapet flags,
  flea-market canopy stalls, and Jacaranda tree).
- Downloads NO-SIGN-IN CC0 PBR textures, 3D photogrammetry models, and Highveld
  daylight HDRI directly from api.polyhaven.com.
- Exports GLB + renders 1280x720 Cycles CPU preview (40 samples, no OIDN).
"""

import json
import math
import os
import subprocess
import sys
import bpy
import bmesh
from mathutils import Vector, Euler, Matrix
from PIL import Image, ImageDraw, ImageFont

# ---------------------------------------------------------------------------
# Paths & Constants
# ---------------------------------------------------------------------------
BASE_DIR = "/working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d"
CACHE_DIR = os.path.join(BASE_DIR, "intermediate", "loc07_cache")
OUT_DIR = os.path.join(BASE_DIR, "output", "loc07")
GLB_PATH = os.path.join(OUT_DIR, "avondale_shopping_centre.glb")
PNG_PATH = os.path.join(OUT_DIR, "preview_loc07_avondale_centre.png")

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
    """Download CC0 PBR maps (Diffuse, Rough, nor_gl, Metal, AO) from Poly Haven."""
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
            mix_ao.inputs["Fac"].default_value = 0.45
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


def make_glass_material(name: str, tint=(0.76, 0.85, 0.86, 1.0), rough=0.05):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = tint
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["IOR"].default_value = 1.52
    bsdf.inputs["Transmission"].default_value = 0.0
    bsdf.inputs["Alpha"].default_value = 0.35
    bsdf.inputs["Specular"].default_value = 0.65
    return mat


def make_emissive_material(name: str, color=(1.0, 0.90, 0.72, 1.0), strength=6.0):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = color
    bsdf.inputs["Emission"].default_value = color
    bsdf.inputs["Emission Strength"].default_value = strength
    bsdf.inputs["Roughness"].default_value = 0.25
    return mat


def make_signage_material(name: str, title: str, subtitle: str, bg_rgb, fg_rgb, accent_rgb):
    """Generate a crisp commercial signage PNG via PIL and bind to a PBR lightbox material."""
    img_path = os.path.join(CACHE_DIR, "signs", f"{name}.png")
    os.makedirs(os.path.dirname(img_path), exist_ok=True)
    W, H = 1024, 320
    im = Image.new("RGB", (W, H), bg_rgb)
    draw = ImageDraw.Draw(im)

    # Accent border & stripe
    draw.rectangle([0, 0, W - 1, 22], fill=accent_rgb)
    draw.rectangle([0, H - 22, W - 1, H - 1], fill=accent_rgb)
    draw.rectangle([14, 14, W - 15, H - 15], outline=fg_rgb, width=4)

    font_paths = [
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
        "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf",
    ]
    fp = next((p for p in font_paths if os.path.exists(p)), None)
    f_big = ImageFont.truetype(fp, 74) if fp else ImageFont.load_default()
    f_sub = ImageFont.truetype(fp, 34) if fp else ImageFont.load_default()

    tb = draw.textbbox((0, 0), title, font=f_big)
    tw, th = tb[2] - tb[0], tb[3] - tb[1]
    draw.text(((W - tw) // 2, 74), title, fill=fg_rgb, font=f_big)

    sb = draw.textbbox((0, 0), subtitle, font=f_sub)
    sw, sh = sb[2] - sb[0], sb[3] - sb[1]
    draw.text(((W - sw) // 2, 188), subtitle, fill=accent_rgb, font=f_sub)
    im.save(img_path)

    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(img_path, check_existing=True)
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission"])
    bsdf.inputs["Emission Strength"].default_value = 0.35
    bsdf.inputs["Roughness"].default_value = 0.22
    bsdf.inputs["Coat Weight" if "Coat Weight" in bsdf.inputs else "Clearcoat"].default_value = 0.35
    return mat


def apply_box_uv(obj, scale=1.0):
    """Assign clean real-world-scaled cubic UVs directly in bmesh."""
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
    bevel_width=0.015,
    bevel_segments=2,
    mat=None,
    uv_scale=0.5,
    collection=None,
):
    """Create a beveled architectural mesh (never flat un-beveled primitives)."""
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


# ---------------------------------------------------------------------------
# Custom Architectural Builders (High-Detail BMesh)
# ---------------------------------------------------------------------------
def build_corrugated_fascia(name, length, height, depth, location, rot_z_deg, mat, col):
    """Build ribbed horizontal box-profile metal cladding matching Avondale Shopping Centre."""
    bm = bmesh.new()
    # Backing box
    ret = bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector((length, depth, height)), verts=ret["verts"])

    # Horizontal trapezoidal cladding ribs on the front (-Y) face
    num_ribs = 12
    rib_pitch = height / num_ribs
    rib_h = rib_pitch * 0.48
    rib_d = 0.045
    for i in range(num_ribs):
        z_c = -height * 0.5 + (i + 0.5) * rib_pitch
        r = bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.scale(bm, vec=Vector((length + 0.01, rib_d, rib_h)), verts=r["verts"])
        bmesh.ops.translate(bm, vec=Vector((0.0, -depth * 0.5 - rib_d * 0.45, z_c)), verts=r["verts"])

    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=0.008, segments=1, affect="EDGES", clamp_overlap=True)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    obj.location = location
    obj.rotation_euler = (0.0, 0.0, math.radians(rot_z_deg))
    col.objects.link(obj)
    apply_box_uv(obj, scale=0.45)
    obj.data.materials.append(mat)
    for p in obj.data.polygons:
        p.use_smooth = True
    obj.data.use_auto_smooth = True
    obj.data.auto_smooth_angle = math.radians(35)
    return obj


def build_market_canopy_stall(name, center_xy, z_base, canopy_mat, metal_mat, col):
    """Build a realistic Avondale Flea Market 3.0m x 3.0m steel-frame draped canopy stall."""
    cx, cy = center_xy
    half = 1.45
    pole_h = 2.45
    peak_h = 3.15

    # 4 telescopic steel corner legs + base plates + cross trusses
    for sx in (-1, 1):
        for sy in (-1, 1):
            px, py = cx + sx * half, cy + sy * half
            create_beveled_box(
                f"{name}_Leg_{sx}_{sy}",
                size=(0.055, 0.055, pole_h),
                location=(px, py, z_base + pole_h * 0.5),
                bevel_width=0.006,
                mat=metal_mat,
                collection=col,
            )
            create_beveled_box(
                f"{name}_Foot_{sx}_{sy}",
                size=(0.14, 0.14, 0.02),
                location=(px, py, z_base + 0.01),
                bevel_width=0.004,
                mat=metal_mat,
                collection=col,
            )

    # Perimeter eave bars
    create_beveled_box(f"{name}_BarF", (half * 2, 0.04, 0.04), (cx, cy - half, z_base + pole_h - 0.12), bevel_width=0.005, mat=metal_mat, collection=col)
    create_beveled_box(f"{name}_BarB", (half * 2, 0.04, 0.04), (cx, cy + half, z_base + pole_h - 0.12), bevel_width=0.005, mat=metal_mat, collection=col)
    create_beveled_box(f"{name}_BarL", (0.04, half * 2, 0.04), (cx - half, cy, z_base + pole_h - 0.12), bevel_width=0.005, mat=metal_mat, collection=col)
    create_beveled_box(f"{name}_BarR", (0.04, half * 2, 0.04), (cx + half, cy, z_base + pole_h - 0.12), bevel_width=0.005, mat=metal_mat, collection=col)

    # Subdivided draped pyramid canopy tarp with natural catenary sag + scalloped valance
    bm = bmesh.new()
    grid_n = 16
    verts_grid = []
    w = half * 2.08
    for iy in range(grid_n + 1):
        row = []
        v = iy / grid_n
        y = (v - 0.5) * w
        for ix in range(grid_n + 1):
            u = ix / grid_n
            x = (u - 0.5) * w
            # Pyramid height from center + realistic fabric catenary sag
            d_edge = max(abs(x), abs(y)) / (w * 0.5)
            h_lin = (1.0 - d_edge) * (peak_h - pole_h)
            sag = -0.09 * math.sin(d_edge * math.pi) * (1.0 - 0.35 * abs(abs(x) - abs(y)) / (w * 0.5))
            ripple = 0.012 * math.sin(u * math.pi * 6.0) * math.sin(v * math.pi * 6.0) * d_edge
            z = z_base + pole_h + h_lin + sag + ripple
            vt = bm.verts.new((cx + x, cy + y, z))
            row.append(vt)
        verts_grid.append(row)

    for iy in range(grid_n):
        for ix in range(grid_n):
            bm.faces.new((
                verts_grid[iy][ix],
                verts_grid[iy][ix + 1],
                verts_grid[iy + 1][ix + 1],
                verts_grid[iy + 1][ix],
            ))

    # Add hanging valance skirt around all 4 edges with subtle wave
    skirt_drop = 0.28
    def add_skirt(edge_verts):
        prev_bot = None
        for idx, tv in enumerate(edge_verts):
            wave = 0.018 * math.sin(idx * 1.1)
            bv = bm.verts.new((tv.co.x, tv.co.y, tv.co.z - skirt_drop + wave))
            if prev_bot is not None:
                bm.faces.new((edge_verts[idx - 1], tv, bv, prev_bot))
            prev_bot = bv

    add_skirt([verts_grid[0][i] for i in range(grid_n + 1)])
    add_skirt([verts_grid[i][grid_n] for i in range(grid_n + 1)])
    add_skirt([verts_grid[grid_n][grid_n - i] for i in range(grid_n + 1)])
    add_skirt([verts_grid[grid_n - i][0] for i in range(grid_n + 1)])

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(f"{name}_Canopy")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(f"{name}_Canopy", mesh)
    col.objects.link(obj)
    apply_box_uv(obj, scale=0.8)
    obj.data.materials.append(canopy_mat)
    # Give fabric real thickness
    sol = obj.modifiers.new("Solidify", "SOLIDIFY")
    sol.thickness = 0.012
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj


def build_flagpole(name, base_pos, rot_z_deg, pole_mat, flag_mat, col):
    """Angled parapet flagpole matching Avondale Shopping Centre's real roof edge."""
    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm, cap_ends=True, cap_tris=False, segments=16, radius1=0.026, radius2=0.018, depth=2.3
    )
    mesh = bpy.data.meshes.new(f"{name}_Pole")
    bm.to_mesh(mesh)
    bm.free()
    pole = bpy.data.objects.new(f"{name}_Pole", mesh)
    pole.location = (base_pos[0], base_pos[1], base_pos[2] + 0.95)
    pole.rotation_euler = (math.radians(-26), 0.0, math.radians(rot_z_deg))
    col.objects.link(pole)
    pole.data.materials.append(pole_mat)
    for p in pole.data.polygons:
        p.use_smooth = True

    # Draped waving flag mesh
    bm = bmesh.new()
    nx, nz = 10, 6
    grid = []
    for iz in range(nz + 1):
        row = []
        for ix in range(nx + 1):
            u = ix / nx
            v = iz / nz
            x = u * 0.95
            y = 0.06 * math.sin(u * math.pi * 2.5) * u
            z = (v - 0.5) * 0.52 - 0.08 * u * u
            row.append(bm.verts.new((x, y, z)))
        grid.append(row)
    for iz in range(nz):
        for ix in range(nx):
            bm.faces.new((grid[iz][ix], grid[iz][ix + 1], grid[iz + 1][ix + 1], grid[iz + 1][ix]))
    fmesh = bpy.data.meshes.new(f"{name}_Flag")
    bm.to_mesh(fmesh)
    bm.free()
    flag = bpy.data.objects.new(f"{name}_Flag", fmesh)
    flag.location = (base_pos[0], base_pos[1] - 0.45, base_pos[2] + 1.65)
    flag.rotation_euler = (0.0, 0.0, math.radians(rot_z_deg + 15))
    col.objects.link(flag)
    apply_box_uv(flag, scale=1.2)
    flag.data.materials.append(flag_mat)
    for p in flag.data.polygons:
        p.use_smooth = True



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

    # Collections
    col_arch = bpy.data.collections.new("Architecture")
    col_stalls = bpy.data.collections.new("FleaMarketStalls")
    col_props = bpy.data.collections.new("CC0_Photogrammetry_Props")
    col_lights = bpy.data.collections.new("Lighting_Camera")
    for c in (col_arch, col_stalls, col_props, col_lights):
        scene.collection.children.link(c)

    # ---- PBR Materials (100% Poly Haven CC0) ----
    mat_asphalt = make_pbr_material("PBR_Asphalt", "asphalt_02", uv_scale=(0.25, 0.25), normal_strength=1.1)
    mat_pavers = make_pbr_material("PBR_Pavers", "interlocking_concrete_pavers", uv_scale=(0.55, 0.55), normal_strength=1.0)
    mat_stucco = make_pbr_material("PBR_CreamStucco", "beige_wall_001", uv_scale=(0.45, 0.45), tint=(0.98, 0.95, 0.89, 1.0), tint_fac=0.25)
    mat_soffit = make_pbr_material("PBR_SoffitPlaster", "painted_plaster_wall", uv_scale=(0.4, 0.4))
    mat_fascia = make_pbr_material("PBR_RibbedMetalFascia", "box_profile_metal_sheet", uv_scale=(0.5, 0.5), metal_override=0.82, rough_mult=0.75, normal_strength=1.15)
    mat_curb_white = make_pbr_material("PBR_CurbWhite", "brushed_concrete", uv_scale=(1.0, 1.0), tint=(0.95, 0.94, 0.90, 1.0), tint_fac=0.55)
    mat_curb_black = make_pbr_material("PBR_CurbBlack", "brushed_concrete", uv_scale=(1.0, 1.0), tint=(0.14, 0.14, 0.15, 1.0), tint_fac=0.85)
    mat_dark_metal = make_pbr_material("PBR_DarkAluminum", "brushed_concrete", uv_scale=(1.5, 1.5), tint=(0.12, 0.13, 0.15, 1.0), tint_fac=0.92, metal_override=0.85, rough_mult=0.45)
    mat_steel_pole = make_pbr_material("PBR_GalvanizedSteel", "box_profile_metal_sheet", uv_scale=(1.0, 1.0), metal_override=0.9, rough_mult=0.4)
    mat_glass = make_glass_material("PBR_ShopfrontGlass")
    mat_downlight = make_emissive_material("Emissive_ColonnadeLight", (1.0, 0.92, 0.78, 1.0), strength=8.0)
    mat_shop_glow = make_emissive_material("Emissive_ShopInterior", (1.0, 0.88, 0.68, 1.0), strength=2.6)
    mat_paint_line = make_pbr_material("PBR_ParkingLine", "painted_plaster_wall", uv_scale=(2.0, 2.0), tint=(0.94, 0.92, 0.85, 1.0), tint_fac=0.7)

    # Flea-market canopy fabrics (Poly Haven CC0 fabric/linen)
    mat_canopy_blue = make_pbr_material("PBR_CanopyBlue", "rough_linen", uv_scale=(1.2, 1.2), tint=(0.14, 0.34, 0.68, 1.0), tint_fac=0.85)
    mat_canopy_red = make_pbr_material("PBR_CanopyTerracotta", "fabric_pattern_05", uv_scale=(1.5, 1.5), tint=(0.76, 0.24, 0.18, 1.0), tint_fac=0.72)
    mat_canopy_green = make_pbr_material("PBR_CanopyGreen", "rough_linen", uv_scale=(1.2, 1.2), tint=(0.15, 0.46, 0.26, 1.0), tint_fac=0.82)
    mat_flag_zim = make_pbr_material("PBR_FlagFabric", "fabric_pattern_07", uv_scale=(1.5, 1.5), tint=(0.88, 0.68, 0.18, 1.0), tint_fac=0.65)

    # Commercial fascia signage boards (matching Avondale Harare)
    mat_sign_main = make_signage_material(
        "Sign_AvondaleCentre", "AVONDALE CENTRE", "KING GEORGE RD • HARARE",
        bg_rgb=(18, 44, 92), fg_rgb=(245, 247, 250), accent_rgb=(232, 174, 34)
    )
    mat_sign_pharm = make_signage_material(
        "Sign_AvondalePharmacy", "AVONDALE PHARMACY", "DISPENSARY & WELLNESS",
        bg_rgb=(240, 245, 242), fg_rgb=(16, 88, 56), accent_rgb=(24, 148, 92)
    )
    mat_sign_cafe = make_signage_material(
        "Sign_SecondStCoffee", "SECOND ST. COFFEE", "ROASTERY • BAKERY • BOOKS",
        bg_rgb=(42, 28, 22), fg_rgb=(245, 232, 208), accent_rgb=(210, 134, 48)
    )
    mat_sign_market = make_signage_material(
        "Sign_FleaMarket", "AVONDALE FLEA MARKET", "CRAFTS • TEXTILES • CURIOS",
        bg_rgb=(156, 38, 28), fg_rgb=(252, 244, 228), accent_rgb=(238, 186, 44)
    )

    # ---- 1. Parking Forecourt & Elevated Walkway ----
    # Asphalt parking lot (Z = 0.0 top)
    create_beveled_box(
        "Parking_Forecourt_Asphalt",
        size=(32.0, 24.0, 0.20),
        location=(0.0, -3.5, -0.10),
        bevel_width=0.01,
        mat=mat_asphalt,
        uv_scale=0.35,
        collection=col_arch,
    )

    # Painted parking bay stripes
    for x_line in (-10.0, -7.2, -4.4, -1.6, 1.2):
        create_beveled_box(
            f"Parking_Stripe_{x_line:.1f}",
            size=(0.12, 4.4, 0.008),
            location=(x_line, -6.2, 0.004),
            bevel_width=0.002,
            mat=mat_paint_line,
            collection=col_arch,
        )

    # Elevated colonnade & flea-market paved apron (Z = 0.16 top)
    create_beveled_box(
        "Colonnade_Paved_Apron",
        size=(24.0, 8.6, 0.16),
        location=(-2.0, 2.3, 0.08),
        bevel_width=0.018,
        mat=mat_pavers,
        uv_scale=0.5,
        collection=col_arch,
    )
    # Market plaza paved extension on right side
    create_beveled_box(
        "FleaMarket_Plaza_Paving",
        size=(11.5, 11.0, 0.16),
        location=(7.8, -2.8, 0.08),
        bevel_width=0.018,
        mat=mat_pavers,
        uv_scale=0.5,
        collection=col_arch,
    )

    # Iconic Avondale Black-and-White Painted Concrete Curbs along front edge (Y = -2.05)
    curb_len = 0.90
    for i in range(18):
        cx = -13.5 + i * (curb_len + 0.02)
        cmat = mat_curb_black if i % 2 == 0 else mat_curb_white
        create_beveled_box(
            f"Parking_Curb_Front_{i:02d}",
            size=(curb_len, 0.24, 0.18),
            location=(cx, -2.05, 0.09),
            bevel_width=0.025,
            mat=cmat,
            collection=col_arch,
        )
    # Return curb along market plaza edge (X = 2.0, Y from -2.2 to -8.0)
    for i in range(7):
        cy = -2.55 - i * (curb_len + 0.02)
        cmat = mat_curb_white if i % 2 == 0 else mat_curb_black
        create_beveled_box(
            f"Parking_Curb_Side_{i:02d}",
            size=(0.24, curb_len, 0.18),
            location=(2.05, cy, 0.09),
            bevel_width=0.025,
            mat=cmat,
            collection=col_arch,
        )

    # ---- 2. Main Avondale Shopping Centre Retail Building & Colonnade ----
    # Recessed back storefront wall (Y = 4.0)
    create_beveled_box(
        "Retail_Main_Block",
        size=(21.5, 4.6, 4.8),
        location=(-2.2, 6.2, 0.16 + 2.4),
        bevel_width=0.02,
        mat=mat_stucco,
        uv_scale=0.35,
        collection=col_arch,
    )

    # Shaded colonnade soffit slab overhanging from Y = 4.0 to Y = -1.2 (Z = 3.55)
    create_beveled_box(
        "Colonnade_Canopy_Soffit",
        size=(22.4, 5.4, 0.28),
        location=(-2.2, 1.45, 3.68),
        bevel_width=0.015,
        mat=mat_soffit,
        uv_scale=0.35,
        collection=col_arch,
    )

    # Signature Ribbed Metal Fascia (front & right return, Z = 3.65 to 5.25)
    build_corrugated_fascia(
        "Avondale_Ribbed_Fascia_Front",
        length=22.5,
        height=1.62,
        depth=0.32,
        location=(-2.2, -1.18, 4.48),
        rot_z_deg=0.0,
        mat=mat_fascia,
        col=col_arch,
    )
    build_corrugated_fascia(
        "Avondale_Ribbed_Fascia_Right",
        length=5.6,
        height=1.62,
        depth=0.32,
        location=(9.05, 1.55, 4.48),
        rot_z_deg=90.0,
        mat=mat_fascia,
        col=col_arch,
    )
    # Parapet aluminum coping cap
    create_beveled_box(
        "Fascia_Coping_Front",
        size=(22.7, 0.42, 0.10),
        location=(-2.2, -1.18, 5.33),
        bevel_width=0.012,
        mat=mat_dark_metal,
        collection=col_arch,
    )
    create_beveled_box(
        "Fascia_Coping_Right",
        size=(0.42, 5.8, 0.10),
        location=(9.05, 1.55, 5.33),
        bevel_width=0.012,
        mat=mat_dark_metal,
        collection=col_arch,
    )

    # 6 Square Beveled Colonnade Columns (matching real Avondale Shopping Centre rhythm)
    col_xs = [-12.2, -8.2, -4.2, -0.2, 3.8, 7.8]
    for idx, cx in enumerate(col_xs):
        # Plinth base
        create_beveled_box(
            f"Colonnade_Plinth_{idx}",
            size=(0.56, 0.56, 0.28),
            location=(cx, -0.92, 0.16 + 0.14),
            bevel_width=0.015,
            mat=mat_curb_white,
            collection=col_arch,
        )
        # Main stucco shaft
        create_beveled_box(
            f"Colonnade_Column_{idx}",
            size=(0.44, 0.44, 3.16),
            location=(cx, -0.92, 0.44 + 1.58),
            bevel_width=0.018,
            mat=mat_stucco,
            uv_scale=0.5,
            collection=col_arch,
        )
        # Capital reveal
        create_beveled_box(
            f"Colonnade_Cap_{idx}",
            size=(0.52, 0.52, 0.12),
            location=(cx, -0.92, 3.54),
            bevel_width=0.012,
            mat=mat_dark_metal,
            collection=col_arch,
        )
        # Recessed colonnade ceiling downlight
        create_beveled_box(
            f"Colonnade_Downlight_{idx}",
            size=(0.30, 0.30, 0.03),
            location=(cx, 1.2, 3.53),
            bevel_width=0.005,
            mat=mat_downlight,
            collection=col_arch,
        )

    # Glazed Storefront Bays under Colonnade (between pilasters at Y = 3.82)
    bay_centers = [-10.2, -6.2, -2.2, 1.8, 5.8]
    for b_idx, bx in enumerate(bay_centers):
        # Pilaster divider
        create_beveled_box(
            f"Storefront_Pilaster_{b_idx}",
            size=(0.38, 0.36, 3.40),
            location=(bx - 2.0, 3.82, 0.16 + 1.70),
            bevel_width=0.015,
            mat=mat_stucco,
            collection=col_arch,
        )
        # Aluminum perimeter frame
        create_beveled_box(f"Bay_{b_idx}_TopFrame", (3.62, 0.14, 0.10), (bx, 3.85, 3.35), bevel_width=0.008, mat=mat_dark_metal, collection=col_arch)
        create_beveled_box(f"Bay_{b_idx}_BotKick", (3.62, 0.16, 0.32), (bx, 3.85, 0.32), bevel_width=0.008, mat=mat_dark_metal, collection=col_arch)
        # Vertical mullions & double door frame
        for mx in (-1.78, -0.78, 0.78, 1.78):
            create_beveled_box(f"Bay_{b_idx}_Mullion_{mx:.2f}", (0.07, 0.12, 3.05), (bx + mx, 3.85, 1.86), bevel_width=0.006, mat=mat_dark_metal, collection=col_arch)
        # Transom bar
        create_beveled_box(f"Bay_{b_idx}_Transom", (3.60, 0.10, 0.07), (bx, 3.85, 2.52), bevel_width=0.005, mat=mat_dark_metal, collection=col_arch)
        # Architectural Glass pane
        create_beveled_box(f"Bay_{b_idx}_Glass", (3.52, 0.03, 2.95), (bx, 3.86, 1.86), bevel_width=0.002, mat=mat_glass, collection=col_arch)
        # Warm interior shop glow backing (gives real depth behind glass)
        create_beveled_box(f"Bay_{b_idx}_InteriorGlow", (3.30, 0.06, 2.40), (bx, 4.18, 1.75), bevel_width=0.005, mat=mat_shop_glow, collection=col_arch)
        # Stainless door pull handles
        for hx in (-0.12, 0.12):
            create_beveled_box(f"Bay_{b_idx}_Handle_{hx:.2f}", (0.03, 0.08, 0.55), (bx + hx, 3.76, 1.25), bevel_width=0.006, mat=mat_steel_pole, collection=col_arch)

    # Illuminated Commercial Signage Lightboxes on the Ribbed Fascia
    signs = [
        ("Lightbox_Main", -2.2, 4.2, 1.15, mat_sign_main),
        ("Lightbox_Pharmacy", -8.2, 3.6, 1.05, mat_sign_pharm),
        ("Lightbox_Coffee", 3.6, 3.6, 1.05, mat_sign_cafe),
    ]
    for sname, sx, sw, sh, smat in signs:
        # Aluminum lightbox casing
        create_beveled_box(
            f"{sname}_Frame",
            size=(sw + 0.14, 0.18, sh + 0.14),
            location=(sx, -1.42, 4.48),
            bevel_width=0.015,
            mat=mat_dark_metal,
            collection=col_arch,
        )
        # Front sign panel with exact planar UV [0..1]
        bm = bmesh.new()
        v1 = bm.verts.new((-sw * 0.5, 0.0, -sh * 0.5))
        v2 = bm.verts.new((sw * 0.5, 0.0, -sh * 0.5))
        v3 = bm.verts.new((sw * 0.5, 0.0, sh * 0.5))
        v4 = bm.verts.new((-sw * 0.5, 0.0, sh * 0.5))
        f = bm.faces.new((v1, v2, v3, v4))
        uv_layer = bm.loops.layers.uv.verify()
        uvs = [(0, 0), (1, 0), (1, 1), (0, 1)]
        for loop, uv in zip(f.loops, uvs):
            loop[uv_layer].uv = uv
        smesh = bpy.data.meshes.new(f"{sname}_Face")
        bm.to_mesh(smesh)
        bm.free()
        sobj = bpy.data.objects.new(f"{sname}_Face", smesh)
        sobj.location = (sx, -1.52, 4.48)
        col_arch.objects.link(sobj)
        sobj.data.materials.append(smat)

    # Market signage board on the right return fascia
    create_beveled_box("Lightbox_Market_Frame", (0.18, 3.2, 1.12), (9.24, 1.55, 4.48), bevel_width=0.015, mat=mat_dark_metal, collection=col_arch)
    bm = bmesh.new()
    sw, sh = 3.05, 0.98
    v1 = bm.verts.new((0.0, -sw * 0.5, -sh * 0.5))
    v2 = bm.verts.new((0.0, sw * 0.5, -sh * 0.5))
    v3 = bm.verts.new((0.0, sw * 0.5, sh * 0.5))
    v4 = bm.verts.new((0.0, -sw * 0.5, sh * 0.5))
    f = bm.faces.new((v1, v2, v3, v4))
    uv_layer = bm.loops.layers.uv.verify()
    for loop, uv in zip(f.loops, [(0, 0), (1, 0), (1, 1), (0, 1)]):
        loop[uv_layer].uv = uv
    mmesh = bpy.data.meshes.new("Lightbox_Market_Face")
    bm.to_mesh(mmesh)
    bm.free()
    mobj = bpy.data.objects.new("Lightbox_Market_Face", mmesh)
    mobj.location = (9.34, 1.55, 4.48)
    col_arch.objects.link(mobj)
    mobj.data.materials.append(mat_sign_market)

    # Angled rooftop parapet flagpoles (just like the Avondale Shopping Centre photo)
    for idx, fx in enumerate((-5.8, 0.6, 6.4)):
        build_flagpole(f"ParapetFlag_{idx}", (fx, -1.25, 5.25), 0.0, mat_steel_pole, mat_flag_zim, col_arch)

    # ---- 3. Avondale Flea Market Canopy Stalls ----
    build_market_canopy_stall("Stall_Blue", (4.5, -4.6), 0.16, mat_canopy_blue, mat_steel_pole, col_stalls)
    build_market_canopy_stall("Stall_Terracotta", (8.2, -4.6), 0.16, mat_canopy_red, mat_steel_pole, col_stalls)
    build_market_canopy_stall("Stall_Green", (6.3, -8.3), 0.16, mat_canopy_green, mat_steel_pole, col_stalls)

    # ---- 4. Real Poly Haven CC0 Photogrammetry 3D Models ----
    # Hero Jacaranda Tree framing the plaza & parking forecourt (Harare signature!)
    mat_bark = make_pbr_material("PBR_JacarandaBark", "bark_brown_02", uv_scale=(1.2, 1.2))
    build_jacaranda_tree("Hero_Jacaranda_Left", (-10.8, -5.0, 0.0), 1.15, mat_bark, col_props)
    build_jacaranda_tree("Hero_Jacaranda_Right", (11.2, -1.6, 0.16), 1.05, mat_bark, col_props)

    # Planter boxes & potted greenery along the colonnade walkway
    import_polyhaven_model("planter_box_01", "Planter_Col_1", (-6.2, -0.8, 0.16), rotation_z_deg=0, scale=1.0, res="1k", target_collection=col_props, snap_to_z=0.16)
    import_polyhaven_model("planter_box_01", "Planter_Col_2", (1.8, -0.8, 0.16), rotation_z_deg=0, scale=1.0, res="1k", target_collection=col_props, snap_to_z=0.16)
    import_polyhaven_model("potted_plant_01", "Potted_Entrance_L", (-3.5, 2.8, 0.16), rotation_z_deg=15, scale=1.1, res="1k", target_collection=col_props, snap_to_z=0.16)
    import_polyhaven_model("potted_plant_01", "Potted_Entrance_R", (-0.9, 2.8, 0.16), rotation_z_deg=-30, scale=1.1, res="1k", target_collection=col_props, snap_to_z=0.16)
    import_polyhaven_model("shrub_02", "Planter_Shrub_1", (-6.2, -0.8, 0.65), rotation_z_deg=20, scale=0.85, res="1k", target_collection=col_props, snap_to_z=0.58)
    import_polyhaven_model("shrub_02", "Planter_Shrub_2", (1.8, -0.8, 0.65), rotation_z_deg=70, scale=0.85, res="1k", target_collection=col_props, snap_to_z=0.58)

    # Street furniture & lighting
    import_polyhaven_model("painted_wooden_bench", "Walkway_Bench_1", (-10.2, 0.6, 0.16), rotation_z_deg=0, scale=1.0, res="1k", target_collection=col_props, snap_to_z=0.16)
    import_polyhaven_model("painted_wooden_bench", "Plaza_Seating", (0.2, 0.8, 0.16), rotation_z_deg=0, scale=0.85, res="1k", target_collection=col_props, snap_to_z=0.16)
    import_polyhaven_model("metal_trash_can", "Plaza_Bin_1", (-4.8, -0.85, 0.16), rotation_z_deg=15, scale=1.0, res="1k", target_collection=col_props, snap_to_z=0.16)
    import_polyhaven_model("street_lamp_01", "Forecourt_Lamp_1", (-8.8, -2.35, 0.0), rotation_z_deg=90, scale=1.0, res="1k", target_collection=col_props, snap_to_z=0.0)
    import_polyhaven_model("street_lamp_01", "Forecourt_Lamp_2", (1.6, -2.35, 0.0), rotation_z_deg=90, scale=1.0, res="1k", target_collection=col_props, snap_to_z=0.0)

    # Flea-market stall merchandise, tables, crates, wicker baskets, pottery
    # Stall 1 (Blue)
    import_polyhaven_model("painted_wooden_table", "Stall1_Table", (4.5, -4.6, 0.16), rotation_z_deg=0, scale=1.0, res="1k", target_collection=col_props, snap_to_z=0.16)
    import_polyhaven_model("wicker_basket_01", "Stall1_Basket_1", (3.6, -5.2, 0.16), rotation_z_deg=20, scale=1.1, res="1k", target_collection=col_props, snap_to_z=0.16)
    import_polyhaven_model("wicker_basket_01", "Stall1_Basket_2", (5.2, -5.3, 0.16), rotation_z_deg=-40, scale=1.1, res="1k", target_collection=col_props, snap_to_z=0.16)
    import_polyhaven_model("wooden_crate_01", "Stall1_Crate", (3.4, -3.9, 0.16), rotation_z_deg=12, scale=1.0, res="1k", target_collection=col_props, snap_to_z=0.16)
    import_polyhaven_model("ceramic_pot", "Stall1_Bowl", (4.3, -4.55, 0.92), rotation_z_deg=0, scale=1.4, res="1k", target_collection=col_props, snap_to_z=0.90)
    import_polyhaven_model("ceramic_pot", "Stall1_Pot", (4.85, -4.55, 0.92), rotation_z_deg=35, scale=1.15, res="1k", target_collection=col_props, snap_to_z=0.90)

    # Stall 2 (Terracotta)
    import_polyhaven_model("painted_wooden_table", "Stall2_Table", (8.2, -4.6, 0.16), rotation_z_deg=90, scale=1.25, res="1k", target_collection=col_props, snap_to_z=0.16)
    import_polyhaven_model("wooden_crate_01", "Stall2_Crate_1", (7.3, -5.2, 0.16), rotation_z_deg=-15, scale=1.0, res="1k", target_collection=col_props, snap_to_z=0.16)
    import_polyhaven_model("wooden_crate_01", "Stall2_Crate_2", (9.1, -5.1, 0.16), rotation_z_deg=18, scale=1.0, res="1k", target_collection=col_props, snap_to_z=0.16)
    import_polyhaven_model("wooden_stool_01", "Stall2_Stool", (8.3, -3.6, 0.16), rotation_z_deg=40, scale=1.0, res="1k", target_collection=col_props, snap_to_z=0.16)

    # Stall 3 (Green)
    import_polyhaven_model("painted_wooden_table", "Stall3_Table", (6.3, -8.3, 0.16), rotation_z_deg=10, scale=1.0, res="1k", target_collection=col_props, snap_to_z=0.16)
    import_polyhaven_model("wicker_basket_01", "Stall3_Basket", (5.4, -8.8, 0.16), rotation_z_deg=60, scale=1.15, res="1k", target_collection=col_props, snap_to_z=0.16)
    import_polyhaven_model("wooden_stool_01", "Stall3_Stool", (7.4, -7.6, 0.16), rotation_z_deg=-25, scale=1.0, res="1k", target_collection=col_props, snap_to_z=0.16)

    # ---- 5. Highveld Daylight HDRI & Sun Lighting ----
    hdri_path = download_hdri("kloofendal_43d_clear_puresky", res="1k")
    world = bpy.data.worlds.new("Harare_Highveld_Sky")
    scene.world = world
    world.use_nodes = True
    world.cycles.sampling_method = 'MANUAL'
    world.cycles.sample_map_resolution = 256
    wnt = world.node_tree
    wnt.nodes.clear()
    w_out = wnt.nodes.new("ShaderNodeOutputWorld")
    w_bg = wnt.nodes.new("ShaderNodeBackground")
    w_bg.inputs["Strength"].default_value = 1.15
    w_env = wnt.nodes.new("ShaderNodeTexEnvironment")
    w_env.image = bpy.data.images.load(hdri_path, check_existing=True)
    w_map = wnt.nodes.new("ShaderNodeMapping")
    w_map.inputs["Rotation"].default_value = (0.0, 0.0, math.radians(55))
    w_tc = wnt.nodes.new("ShaderNodeTexCoord")
    wnt.links.new(w_tc.outputs["Generated"], w_map.inputs["Vector"])
    wnt.links.new(w_map.outputs["Vector"], w_env.inputs["Vector"])
    wnt.links.new(w_env.outputs["Color"], w_bg.inputs["Color"])
    wnt.links.new(w_bg.outputs["Background"], w_out.inputs["Surface"])

    # Warm Harare afternoon sun casting crisp colonnade shadows
    sun_data = bpy.data.lights.new("Harare_Afternoon_Sun", type="SUN")
    sun_data.energy = 3.8
    sun_data.color = (1.0, 0.95, 0.86)
    sun_data.angle = math.radians(1.2)
    sun_obj = bpy.data.objects.new("Harare_Afternoon_Sun", sun_data)
    sun_obj.rotation_euler = (math.radians(52), math.radians(18), math.radians(-38))
    col_lights.objects.link(sun_obj)

    # ---- 6. Architectural Hero Camera ----
    cam_data = bpy.data.cameras.new("Avondale_Hero_Cam")
    cam_data.lens = 30.0
    cam_data.clip_end = 250.0
    cam_obj = bpy.data.objects.new("Avondale_Hero_Cam", cam_data)
    cam_obj.location = (-8.5, -14.8, 3.4)
    target = Vector((1.2, -0.8, 2.3))
    direction = target - cam_obj.location
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    col_lights.objects.link(cam_obj)
    scene.camera = cam_obj

    # ---- 7. Render Settings (Cycles CPU, No OIDN, 40 Samples, 1280x720) ----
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
    scene.view_settings.exposure = -0.15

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
    print("\n=== AVONDALE SHOPPING CENTRE BUILD REPORT ===")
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
