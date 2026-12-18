#!/usr/bin/env python3
"""
LOC-05 Workington ZESA Substation — Photorealistic Blender 3.4+ PBR Scene Builder
Grounded directly in real ZESA Holdings / ZETDC Harare Highveld substation photography.

Outputs:
  - GLB: /working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d/output/loc05/workington_substation.glb
  - PNG: /working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d/output/loc05/preview_loc05_workington_substation.png
  - Cache: /tmp/pbr_cache_v2_loc05_zesa
"""

import json
import math
import os
import random
import subprocess
import time
from pathlib import Path

import bpy
import bmesh
from mathutils import Matrix, Vector
from PIL import Image, ImageDraw, ImageFont

# ---------------------------------------------------------------------------
# Paths & Constants
# ---------------------------------------------------------------------------
CACHE_DIR = Path("/tmp/pbr_cache_v2_loc05_zesa")
TEX_DIR = CACHE_DIR / "textures"
HDRI_DIR = CACHE_DIR / "hdri"
MODEL_DIR = CACHE_DIR / "models"
SIGN_DIR = CACHE_DIR / "signs"

OUT_DIR = Path("/working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d/output/loc05")
OUT_GLB = OUT_DIR / "workington_substation.glb"
OUT_PNG = OUT_DIR / "preview_loc05_workington_substation.png"

USER_AGENT = "Mozilla/5.0 (compatible; Google-Agent; +https://developers.google.com/crawling/docs/crawlers-fetchers/google-agent)"

for d in (CACHE_DIR, TEX_DIR, HDRI_DIR, MODEL_DIR, SIGN_DIR, OUT_DIR):
    d.mkdir(parents=True, exist_ok=True)


# ---------------------------------------------------------------------------
# Poly Haven CC0 Downloader
# ---------------------------------------------------------------------------
def _http_get_bytes(url: str, retries: int = 5) -> bytes:
    cmd = [
        "curl", "-fsSL", "--http1.1",
        "--retry", str(retries), "--retry-delay", "2",
        "-H", f"User-Agent: {USER_AGENT}",
        url,
    ]
    res = subprocess.run(cmd, capture_output=True, check=False)
    if res.returncode != 0:
        raise RuntimeError(f"curl failed ({res.returncode}) for {url}: {res.stderr.decode('utf-8', 'ignore')[:300]}")
    return res.stdout


def _download_file(url: str, dest: Path) -> Path:
    dest.parent.mkdir(parents=True, exist_ok=True)
    if dest.exists() and dest.stat().st_size > 1024:
        return dest
    print(f"[PolyHaven] Downloading {url} -> {dest}", flush=True)
    tmp = dest.with_suffix(dest.suffix + ".part")
    cmd = [
        "curl", "-fsSL", "--http1.1",
        "--retry", "5", "--retry-delay", "2",
        "-H", f"User-Agent: {USER_AGENT}",
        "-o", str(tmp),
        url,
    ]
    res = subprocess.run(cmd, capture_output=True, check=False)
    if res.returncode != 0:
        if tmp.exists():
            tmp.unlink()
        raise RuntimeError(f"curl failed ({res.returncode}) for {url}: {res.stderr.decode('utf-8', 'ignore')[:300]}")
    tmp.replace(dest)
    return dest


def fetch_polyhaven_json(asset_id: str) -> dict:
    meta_path = CACHE_DIR / f"meta_{asset_id}.json"
    if meta_path.exists() and meta_path.stat().st_size > 10:
        return json.loads(meta_path.read_text())
    raw = _http_get_bytes(f"https://api.polyhaven.com/files/{asset_id}")
    meta_path.write_bytes(raw)
    return json.loads(raw.decode("utf-8"))


def download_pbr_texture(asset_id: str, res: str = "2k") -> dict:
    """Download Diffuse, Rough, and nor_gl 2K JPG/PNG maps from Poly Haven."""
    meta = fetch_polyhaven_json(asset_id)
    out = {}
    asset_dir = TEX_DIR / asset_id
    asset_dir.mkdir(parents=True, exist_ok=True)
    for map_key in ("Diffuse", "Rough", "nor_gl"):
        if map_key not in meta:
            continue
        res_dict = meta[map_key].get(res) or next(iter(meta[map_key].values()))
        # Prefer jpg for speed & compact GLB packing, fallback to png
        fmt = "jpg" if "jpg" in res_dict else ("png" if "png" in res_dict else next(iter(res_dict.keys())))
        url = res_dict[fmt]["url"]
        fname = asset_dir / f"{asset_id}_{map_key}_{res}.{fmt}"
        out[map_key] = _download_file(url, fname)
    return out


def download_hdri(asset_id: str = "kloofendal_48d_partly_cloudy_puresky", res: str = "2k") -> Path:
    meta = fetch_polyhaven_json(asset_id)
    res_dict = meta["hdri"].get(res) or next(iter(meta["hdri"].values()))
    fmt = "hdr" if "hdr" in res_dict else "exr"
    url = res_dict[fmt]["url"]
    return _download_file(url, HDRI_DIR / f"{asset_id}_{res}.{fmt}")


def download_gltf_model(asset_id: str, res: str = "1k") -> Path:
    meta = fetch_polyhaven_json(asset_id)
    gltf_entry = meta["gltf"][res]["gltf"]
    mdir = MODEL_DIR / asset_id
    mdir.mkdir(parents=True, exist_ok=True)
    main_name = Path(gltf_entry["url"]).name
    gltf_path = _download_file(gltf_entry["url"], mdir / main_name)
    for rel_path, info in gltf_entry.get("include", {}).items():
        _download_file(info["url"], mdir / rel_path)
    return gltf_path


# ---------------------------------------------------------------------------
# Procedural Crisp Signage Textures (PIL)
# ---------------------------------------------------------------------------
def _load_font(size: int, bold: bool = True):
    candidates = [
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf" if bold else "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
        "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf",
    ]
    for p in candidates:
        if os.path.exists(p):
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()


def generate_zesa_warning_sign() -> Path:
    path = SIGN_DIR / "zesa_danger_hv_sign.png"
    W, H = 1024, 768
    img = Image.new("RGB", (W, H), (242, 198, 22))  # Safety Yellow
    draw = ImageDraw.Draw(img)

    # Bold black outer border
    draw.rectangle([18, 18, W - 18, H - 18], outline=(18, 18, 18), width=22)
    # Top black header bar for ZESA HOLDINGS
    draw.rectangle([38, 38, W - 38, 155], fill=(18, 18, 18))
    f_hdr = _load_font(76, True)
    draw.text((W // 2, 96), "ZESA HOLDINGS", fill=(242, 198, 22), font=f_hdr, anchor="mm")

    # Classic yellow/black hazard triangle with lightning bolt on left
    tri = [(210, 200), (85, 435), (335, 435)]
    draw.polygon(tri, fill=(242, 198, 22), outline=(18, 18, 18))
    draw.line(tri + [tri[0]], fill=(18, 18, 18), width=18, joint="curve")
    bolt = [(218, 245), (175, 340), (212, 340), (190, 415), (248, 320), (210, 320), (235, 245)]
    draw.polygon(bolt, fill=(18, 18, 18))

    # Red DANGER pill on right
    draw.rectangle([375, 205, W - 65, 335], fill=(198, 28, 22), outline=(18, 18, 18), width=8)
    f_danger = _load_font(92, True)
    draw.text((670, 270), "DANGER", fill=(250, 250, 250), font=f_danger, anchor="mm")

    f_hv = _load_font(66, True)
    draw.text((670, 395), "HIGH VOLTAGE", fill=(18, 18, 18), font=f_hv, anchor="mm")

    # Divider line
    draw.rectangle([55, 470, W - 55, 482], fill=(18, 18, 18))

    # Bilingual Zimbabwean warning text
    f_sub = _load_font(56, True)
    f_small = _load_font(42, True)
    draw.text((W // 2, 545), "132,000 VOLTS — KEEP OUT", fill=(18, 18, 18), font=f_sub, anchor="mm")
    draw.text((W // 2, 622), "NGOZI • INGOZI • UNAUTHORIZED ENTRY PROHIBITED", fill=(18, 18, 18), font=f_small, anchor="mm")
    draw.text((W // 2, 690), "ZETDC WORKINGTON SUBSTATION — HARARE", fill=(30, 30, 30), font=_load_font(34, True), anchor="mm")

    img.save(path)
    return path


def generate_fire_sand_sign() -> Path:
    path = SIGN_DIR / "fire_sand_stencil.png"
    W, H = 512, 256
    img = Image.new("RGB", (W, H), (218, 52, 24))  # Bright orange-red
    draw = ImageDraw.Draw(img)
    draw.rectangle([12, 12, W - 12, H - 12], outline=(245, 245, 245), width=8)
    draw.text((W // 2, 92), "FIRE SAND", fill=(250, 250, 250), font=_load_font(72, True), anchor="mm")
    draw.text((W // 2, 182), "ELECTRICAL FIRES ONLY", fill=(250, 235, 210), font=_load_font(32, True), anchor="mm")
    img.save(path)
    return path


# ---------------------------------------------------------------------------
# Blender Scene & Material Helpers
# ---------------------------------------------------------------------------
def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)


def load_image_cached(path: Path, colorspace: str = "sRGB") -> bpy.types.Image:
    name = path.name
    if name in bpy.data.images:
        img = bpy.data.images[name]
    else:
        img = bpy.data.images.load(str(path), check_existing=True)
    try:
        img.colorspace_settings.name = colorspace
    except Exception:
        pass
    return img


def make_pbr_material(
    name: str,
    tex_maps: dict = None,
    uv_scale=(1.0, 1.0),
    base_color=(0.7, 0.7, 0.7, 1.0),
    tint_factor: float = 0.0,
    hsv_adjust=None,  # (hue, sat, val)
    metallic: float = 0.0,
    roughness_base: float = 0.5,
    roughness_scale: float = 1.0,
    normal_strength: float = 0.8,
    clearcoat: float = 0.0,
    clearcoat_roughness: float = 0.1,
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (600, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (250, 0)
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    bsdf.inputs["Base Color"].default_value = base_color
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness_base
    if "Clearcoat" in bsdf.inputs:
        bsdf.inputs["Clearcoat"].default_value = clearcoat
        bsdf.inputs["Clearcoat Roughness"].default_value = clearcoat_roughness

    if not tex_maps:
        return mat

    tex_coord = nt.nodes.new("ShaderNodeTexCoord")
    tex_coord.location = (-900, 0)
    mapping = nt.nodes.new("ShaderNodeMapping")
    mapping.location = (-700, 0)
    mapping.inputs["Scale"].default_value = (uv_scale[0], uv_scale[1], 1.0)
    nt.links.new(tex_coord.outputs["UV"], mapping.inputs["Vector"])

    # Diffuse / Base Color
    if "Diffuse" in tex_maps:
        tex_diff = nt.nodes.new("ShaderNodeTexImage")
        tex_diff.location = (-420, 260)
        tex_diff.image = load_image_cached(tex_maps["Diffuse"], "sRGB")
        nt.links.new(mapping.outputs["Vector"], tex_diff.inputs["Vector"])
        color_socket = tex_diff.outputs["Color"]

        if hsv_adjust is not None:
            hsv = nt.nodes.new("ShaderNodeHueSaturation")
            hsv.location = (-160, 260)
            hsv.inputs["Hue"].default_value = hsv_adjust[0]
            hsv.inputs["Saturation"].default_value = hsv_adjust[1]
            hsv.inputs["Value"].default_value = hsv_adjust[2]
            nt.links.new(color_socket, hsv.inputs["Color"])
            color_socket = hsv.outputs["Color"]

        if tint_factor > 0.0:
            mix = nt.nodes.new("ShaderNodeMixRGB")
            mix.location = (20, 260)
            mix.blend_type = "MIX"
            mix.inputs["Fac"].default_value = tint_factor
            mix.inputs["Color2"].default_value = base_color
            nt.links.new(color_socket, mix.inputs["Color1"])
            color_socket = mix.outputs["Color"]

        nt.links.new(color_socket, bsdf.inputs["Base Color"])

    # Roughness
    if "Rough" in tex_maps:
        tex_rough = nt.nodes.new("ShaderNodeTexImage")
        tex_rough.location = (-420, -20)
        tex_rough.image = load_image_cached(tex_maps["Rough"], "Non-Color")
        nt.links.new(mapping.outputs["Vector"], tex_rough.inputs["Vector"])

        math_mul = nt.nodes.new("ShaderNodeMath")
        math_mul.location = (-120, -20)
        math_mul.operation = "MULTIPLY"
        math_mul.use_clamp = True
        math_mul.inputs[1].default_value = roughness_scale
        nt.links.new(tex_rough.outputs["Color"], math_mul.inputs[0])

        math_add = nt.nodes.new("ShaderNodeMath")
        math_add.location = (50, -20)
        math_add.operation = "ADD"
        math_add.use_clamp = True
        math_add.inputs[1].default_value = max(0.0, roughness_base - 0.5 * roughness_scale)
        nt.links.new(math_mul.outputs["Value"], math_add.inputs[0])
        nt.links.new(math_add.outputs["Value"], bsdf.inputs["Roughness"])

    # Normal
    if "nor_gl" in tex_maps:
        tex_nor = nt.nodes.new("ShaderNodeTexImage")
        tex_nor.location = (-420, -320)
        tex_nor.image = load_image_cached(tex_maps["nor_gl"], "Non-Color")
        nt.links.new(mapping.outputs["Vector"], tex_nor.inputs["Vector"])

        nor_map = nt.nodes.new("ShaderNodeNormalMap")
        nor_map.location = (-100, -320)
        nor_map.inputs["Strength"].default_value = normal_strength
        nt.links.new(tex_nor.outputs["Color"], nor_map.inputs["Color"])
        nt.links.new(nor_map.outputs["Normal"], bsdf.inputs["Normal"])

    return mat


def make_image_sign_material(name: str, img_path: Path, roughness: float = 0.28) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = load_image_cached(img_path, "sRGB")
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = 0.08
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


# ---------------------------------------------------------------------------
# BMesh Geometry Primitives & Builders (High-Detail Engineering Components)
# ---------------------------------------------------------------------------
def apply_box_uv(bm: bmesh.types.BMesh, scale: float = 1.0):
    uv_layer = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in f.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                u, v = co.x * scale, co.y * scale
            elif ax >= ay and ax >= az:
                u, v = co.y * scale, co.z * scale
            else:
                u, v = co.x * scale, co.z * scale
            loop[uv_layer].uv = (u, v)


def add_box(bm: bmesh.types.BMesh, center, size, rot_euler=(0.0, 0.0, 0.0), mat_idx: int = 0):
    mat = (
        Matrix.Translation(Vector(center))
        @ Matrix.Rotation(rot_euler[2], 4, "Z")
        @ Matrix.Rotation(rot_euler[1], 4, "Y")
        @ Matrix.Rotation(rot_euler[0], 4, "X")
        @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    )
    res = bmesh.ops.create_cube(bm, size=1.0, matrix=mat)
    visited = set()
    for v in res["verts"]:
        for f in v.link_faces:
            if f not in visited:
                visited.add(f)
                f.material_index = mat_idx


def add_strut(bm: bmesh.types.BMesh, p0, p1, width: float = 0.055, mat_idx: int = 0):
    """Add a clean structural steel strut (square/angle-bar profile) connecting p0 -> p1."""
    v0, v1 = Vector(p0), Vector(p1)
    vec = v1 - v0
    length = vec.length
    if length < 1e-4:
        return
    mid = (v0 + v1) * 0.5
    q = Vector((0, 0, 1)).rotation_difference(vec.normalized())
    mat = Matrix.Translation(mid) @ q.to_matrix().to_4x4() @ Matrix.Diagonal((width, width, length, 1.0))
    res = bmesh.ops.create_cube(bm, size=1.0, matrix=mat)
    visited = set()
    for v in res["verts"]:
        for f in v.link_faces:
            if f not in visited:
                visited.add(f)
                f.material_index = mat_idx


def add_cylinder_between(bm: bmesh.types.BMesh, p0, p1, radius: float, segs: int = 12, mat_idx: int = 0, cap: bool = True):
    v0, v1 = Vector(p0), Vector(p1)
    vec = v1 - v0
    length = vec.length
    if length < 1e-4:
        return
    mid = (v0 + v1) * 0.5
    q = Vector((0, 0, 1)).rotation_difference(vec.normalized())
    mat = Matrix.Translation(mid) @ q.to_matrix().to_4x4()
    res = bmesh.ops.create_cone(
        bm,
        cap_ends=cap,
        cap_tris=False,
        segments=segs,
        radius1=radius,
        radius2=radius,
        depth=length,
        matrix=mat,
    )
    visited = set()
    for v in res["verts"]:
        for f in v.link_faces:
            if f not in visited:
                visited.add(f)
                f.material_index = mat_idx


def add_revolved_insulator(
    bm: bmesh.types.BMesh,
    base_pos,
    axis_dir,
    length: float,
    core_radius: float,
    shed_radius: float,
    num_sheds: int = 14,
    segs: int = 16,
    mat_idx_porcelain: int = 0,
    mat_idx_metal: int = 1,
):
    """Build a genuine lathed/revolved multi-shed ribbed HV porcelain insulator."""
    axis = Vector(axis_dir).normalized()
    q = Vector((0, 0, 1)).rotation_difference(axis)
    xform = Matrix.Translation(Vector(base_pos)) @ q.to_matrix().to_4x4()

    # Profile (r, z) points along local Z
    profile = []
    # Bottom metal mounting flange
    flange_h = min(0.10, length * 0.08)
    profile.append((shed_radius * 0.85, 0.0, mat_idx_metal))
    profile.append((shed_radius * 0.85, flange_h, mat_idx_metal))
    profile.append((core_radius * 1.15, flange_h, mat_idx_metal))

    # Alternating wide & narrow porcelain weather sheds
    body_start = flange_h
    body_end = length - flange_h * 1.1
    step = (body_end - body_start) / num_sheds
    for i in range(num_sheds):
        z0 = body_start + i * step
        z1 = z0 + step * 0.25
        z2 = z0 + step * 0.52
        z3 = z0 + step * 0.78
        r_shed = shed_radius if (i % 2 == 0) else shed_radius * 0.82
        profile.append((core_radius, z0, mat_idx_porcelain))
        profile.append((r_shed, z1, mat_idx_porcelain))
        profile.append((r_shed * 0.96, z2, mat_idx_porcelain))
        profile.append((core_radius, z3, mat_idx_porcelain))

    # Top metal cap & terminal stud
    profile.append((core_radius * 1.15, body_end, mat_idx_metal))
    profile.append((shed_radius * 0.65, body_end + 0.02, mat_idx_metal))
    profile.append((shed_radius * 0.65, length, mat_idx_metal))
    profile.append((core_radius * 0.45, length + 0.06, mat_idx_metal))

    rings = []
    for r, z, m_idx in profile:
        ring = []
        for s in range(segs):
            ang = 2.0 * math.pi * s / segs
            p = xform @ Vector((r * math.cos(ang), r * math.sin(ang), z))
            ring.append(bm.verts.new(p))
        rings.append((ring, m_idx))

    for i in range(len(rings) - 1):
        r0, m0 = rings[i]
        r1, m1 = rings[i + 1]
        use_m = m1 if m1 == mat_idx_porcelain else m0
        for s in range(segs):
            s_next = (s + 1) % segs
            try:
                f = bm.faces.new((r0[s], r0[s_next], r1[s_next], r1[s]))
                f.material_index = use_m
                f.smooth = True
            except ValueError:
                pass

    # Cap top and bottom
    try:
        f_bot = bm.faces.new(list(reversed(rings[0][0])))
        f_bot.material_index = mat_idx_metal
        f_top = bm.faces.new(rings[-1][0])
        f_top.material_index = mat_idx_metal
    except ValueError:
        pass


def add_lattice_column(
    bm: bmesh.types.BMesh,
    base_center,
    height: float,
    w_bot: float = 0.68,
    w_top: float = 0.68,
    bays: int = 12,
    chord_w: float = 0.065,
    brace_w: float = 0.038,
    mat_idx: int = 0,
):
    """Build a true 4-chord open-truss cross-braced galvanized steel lattice tower."""
    bx, by, bz = base_center

    def corners_at(t):
        hw = 0.5 * (w_bot + (w_top - w_bot) * t)
        z = bz + height * t
        return [
            Vector((bx - hw, by - hw, z)),
            Vector((bx + hw, by - hw, z)),
            Vector((bx + hw, by + hw, z)),
            Vector((bx - hw, by + hw, z)),
        ]

    c_bot = corners_at(0.0)
    c_top = corners_at(1.0)
    # 4 corner chords
    for i in range(4):
        add_strut(bm, c_bot[i], c_top[i], width=chord_w, mat_idx=mat_idx)

    # Cross-bracing on all 4 faces
    for b in range(bays):
        t0 = b / bays
        t1 = (b + 1) / bays
        p0 = corners_at(t0)
        p1 = corners_at(t1)
        for face in range(4):
            nxt = (face + 1) % 4
            # Horizontal tie-bar
            add_strut(bm, p1[face], p1[nxt], width=brace_w, mat_idx=mat_idx)
            # X-bracing diagonals
            add_strut(bm, p0[face], p1[nxt], width=brace_w * 0.85, mat_idx=mat_idx)
            add_strut(bm, p0[nxt], p1[face], width=brace_w * 0.85, mat_idx=mat_idx)


def add_lattice_beam(
    bm: bmesh.types.BMesh,
    p_start,
    p_end,
    width: float = 0.68,
    height: float = 0.68,
    bays: int = 18,
    chord_w: float = 0.060,
    brace_w: float = 0.036,
    mat_idx: int = 0,
):
    """Build a horizontal open-lattice box-truss gantry crossbeam between p_start and p_end."""
    v0, v1 = Vector(p_start), Vector(p_end)
    axis = (v1 - v0).normalized()
    up = Vector((0, 0, 1))
    side = axis.cross(up).normalized()
    hw, hh = width * 0.5, height * 0.5

    def ring_at(t):
        c = v0.lerp(v1, t)
        return [
            c - side * hw - up * hh,
            c + side * hw - up * hh,
            c + side * hw + up * hh,
            c - side * hw + up * hh,
        ]

    r0 = ring_at(0.0)
    r1 = ring_at(1.0)
    for i in range(4):
        add_strut(bm, r0[i], r1[i], width=chord_w, mat_idx=mat_idx)

    for b in range(bays):
        t0 = b / bays
        t1 = (b + 1) / bays
        p0 = ring_at(t0)
        p1 = ring_at(t1)
        for face in range(4):
            nxt = (face + 1) % 4
            add_strut(bm, p1[face], p1[nxt], width=brace_w, mat_idx=mat_idx)
            if (b + face) % 2 == 0:
                add_strut(bm, p0[face], p1[nxt], width=brace_w * 0.85, mat_idx=mat_idx)
            else:
                add_strut(bm, p0[nxt], p1[face], width=brace_w * 0.85, mat_idx=mat_idx)


def add_a_frame_leg(
    bm: bmesh.types.BMesh,
    base_center,
    top_center,
    w_bot: float = 0.56,
    w_top: float = 0.34,
    bays: int = 10,
    mat_idx: int = 0,
):
    """Build an angled 4-chord open-lattice leg for A-frame substation portals."""
    v0, v1 = Vector(base_center), Vector(top_center)
    axis = (v1 - v0).normalized()
    ref = Vector((1, 0, 0)) if abs(axis.x) < 0.9 else Vector((0, 1, 0))
    u = axis.cross(ref).normalized()
    v = axis.cross(u).normalized()

    def ring_at(t):
        c = v0.lerp(v1, t)
        hw = 0.5 * (w_bot + (w_top - w_bot) * t)
        return [
            c - u * hw - v * hw,
            c + u * hw - v * hw,
            c + u * hw + v * hw,
            c - u * hw + v * hw,
        ]

    r0, r1 = ring_at(0.0), ring_at(1.0)
    for i in range(4):
        add_strut(bm, r0[i], r1[i], width=0.055, mat_idx=mat_idx)
    for b in range(bays):
        p0 = ring_at(b / bays)
        p1 = ring_at((b + 1) / bays)
        for f in range(4):
            nxt = (f + 1) % 4
            add_strut(bm, p1[f], p1[nxt], width=0.032, mat_idx=mat_idx)
            add_strut(bm, p0[f], p1[nxt], width=0.030, mat_idx=mat_idx)
            add_strut(bm, p0[nxt], p1[f], width=0.030, mat_idx=mat_idx)


def finalize_mesh(name: str, bm: bmesh.types.BMesh, materials: list, uv_scale: float = 0.5, collection=None) -> bpy.types.Object:
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    apply_box_uv(bm, scale=uv_scale)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for m in materials:
        mesh.materials.append(m)
    obj = bpy.data.objects.new(name, mesh)
    (collection or bpy.context.scene.collection).objects.link(obj)
    return obj


def create_catenary_wire(name: str, p0, p1, sag: float, radius: float, mat, steps: int = 18, collection=None):
    """Create a smooth sagging catenary aluminum conductor curve converted to mesh."""
    v0, v1 = Vector(p0), Vector(p1)
    curve_data = bpy.data.curves.new(name=name, type="CURVE")
    curve_data.dimensions = "3D"
    curve_data.bevel_depth = radius
    curve_data.bevel_resolution = 2
    spline = curve_data.splines.new("POLY")
    spline.points.add(steps)
    for i in range(steps + 1):
        t = i / steps
        pt = v0.lerp(v1, t)
        pt.z -= sag * 4.0 * t * (1.0 - t)
        spline.points[i].co = (pt.x, pt.y, pt.z, 1.0)
    curve_data.materials.append(mat)
    obj = bpy.data.objects.new(name, curve_data)
    (collection or bpy.context.scene.collection).objects.link(obj)
    return obj


# ---------------------------------------------------------------------------
# High-Detail Component Mesh Builders (Reusable Data-Blocks)
# ---------------------------------------------------------------------------
def build_hv_transformer_assembly(
    name: str,
    location,
    rot_z: float,
    mats: dict,
    include_fire_box: bool = True,
    collection=None,
):
    """
    Build a complete 132kV/33kV oil-cooled ZESA power transformer on a weathered concrete bund pad:
      - Concrete bund wall + recessed oil-catchment sump with galvanized steel grating + raised plinth
      - Heavy grey/silver steel main tank with vertical I-beam stiffener ribs, top cover bolts, lifting lugs
      - Dense vertical banks of thin cooling radiator fins on both sides + headers + cooling fans
      - Prominent cylindrical white/silver horizontal conservator oil tank mounted high on steel brackets
        with domed ends, oil-level gauge, Buchholz pipe, silica-gel breather & explosion vent gooseneck
      - 3 angled brown-ceramic ribbed HV bushing insulators + 3 MV bushings + neutral bushing
      - Adjacent pale-grey steel marshalling/control cabinet with conduit sweeps
      - Optional bright orange-red fire-sand/safety box beside the transformer
    Returns dict of world-space HV bushing tip positions for catenary wire connections.
    """
    bm = bmesh.new()
    # Material indices:
    # 0: concrete, 1: gravel_dark, 2: galv_steel, 3: xfmr_grey, 4: conservator_white,
    # 5: porcelain_brown, 6: aluminum, 7: cabinet_pale, 8: fire_red, 9: dark_steel
    mat_list = [
        mats["concrete"],
        mats["gravel_dark"],
        mats["galv_steel"],
        mats["xfmr_grey"],
        mats["conservator_white"],
        mats["porcelain_brown"],
        mats["aluminum"],
        mats["cabinet_pale"],
        mats["fire_red"],
        mats["dark_steel"],
    ]

    # 1. Concrete Bund Pad & Recessed Oil-Catchment Sump
    bw, bd, bh = 7.2, 5.4, 0.34
    wall_t = 0.28
    # Outer bund perimeter curb walls
    add_box(bm, (0, -bd / 2 + wall_t / 2, bh / 2), (bw, wall_t, bh), mat_idx=0)
    add_box(bm, (0, bd / 2 - wall_t / 2, bh / 2), (bw, wall_t, bh), mat_idx=0)
    add_box(bm, (-bw / 2 + wall_t / 2, 0, bh / 2), (wall_t, bd - 2 * wall_t, bh), mat_idx=0)
    add_box(bm, (bw / 2 - wall_t / 2, 0, bh / 2), (wall_t, bd - 2 * wall_t, bh), mat_idx=0)
    # Recessed stone/gravel sump floor inside bund
    add_box(bm, (0, 0, 0.14), (bw - 2 * wall_t, bd - 2 * wall_t, 0.12), mat_idx=1)
    # Galvanized steel grating strips across sump
    for gx in (-2.6, -1.8, 1.8, 2.6):
        add_box(bm, (gx, 0, 0.23), (0.52, bd - 0.7, 0.03), mat_idx=2)
    # Raised inner concrete plinth & steel skid rails
    add_box(bm, (0, 0, 0.24), (4.6, 2.8, 0.48), mat_idx=0)
    for ry in (-0.85, 0.85):
        add_box(bm, (0, ry, 0.52), (4.2, 0.14, 0.08), mat_idx=9)

    # 2. Main Heavy Grey/Silver Oil-Cooled Transformer Tank
    tw, td, th = 3.5, 2.05, 2.85
    tank_z0 = 0.56
    tank_zc = tank_z0 + th * 0.5
    add_box(bm, (0, 0, tank_zc), (tw, td, th), mat_idx=3)
    # Top bolted cover flange rim
    add_box(bm, (0, 0, tank_z0 + th + 0.04), (tw + 0.16, td + 0.16, 0.08), mat_idx=3)
    # Perimeter hex bolts along top cover flange
    for bx in [x * 0.35 for x in range(-5, 6)]:
        for by in (-td / 2 - 0.04, td / 2 + 0.04):
            add_box(bm, (bx, by, tank_z0 + th + 0.095), (0.045, 0.045, 0.035), mat_idx=2)
    # Vertical I-beam structural stiffener ribs on front & rear faces
    for rx in (-1.35, -0.75, 0.0, 0.75, 1.35):
        for side_y in (-td / 2 - 0.05, td / 2 + 0.05):
            add_box(bm, (rx, side_y, tank_zc), (0.08, 0.11, th - 0.16), mat_idx=3)
    # Bottom heavy steel base skid channels & lifting jacking pads
    for sx in (-1.55, 1.55):
        add_box(bm, (sx, 0, tank_z0 + 0.06), (0.22, td + 0.24, 0.14), mat_idx=9)
    # Brushed aluminum nameplate on front face
    add_box(bm, (0.0, -td / 2 - 0.02, tank_z0 + 1.45), (0.42, 0.02, 0.28), mat_idx=6)

    # 3. Dense Vertical Banks of Thin Cooling Radiator Fins (Left & Right Sides — crisp visible fin blades)
    fin_h = 2.30
    fin_thick = 0.020
    fin_y_depth = 0.48
    bank_y_offsets = [-0.62, 0.0, 0.62]
    for side_sign in (-1.0, 1.0):
        # Upper & lower horizontal oil header manifolds connecting radiator banks to tank
        for hz in (tank_z0 + 0.40, tank_z0 + th - 0.40):
            add_cylinder_between(
                bm,
                (side_sign * (tw / 2 + 0.18), -0.92, hz),
                (side_sign * (tw / 2 + 0.18), 0.92, hz),
                0.070, segs=10, mat_idx=3,
            )
        for by in bank_y_offsets:
            # Horizontal oil header pipe extending outward through the fin bank
            for hz in (tank_z0 + 0.42, tank_z0 + th - 0.42):
                add_cylinder_between(
                    bm,
                    (side_sign * (tw / 2), by, hz),
                    (side_sign * (tw / 2 + 1.18), by, hz),
                    0.055, segs=10, mat_idx=3,
                )
            # 14 thin vertical cooling radiator fins spaced cleanly along X so every dark gap reads sharply!
            n_fins = 14
            for fi in range(n_fins):
                fx = side_sign * (tw / 2 + 0.18 + fi * 0.072)
                add_box(bm, (fx, by, tank_zc), (fin_thick, fin_y_depth, fin_h), mat_idx=3)
        # Cooling fan shrouds mounted below radiator banks
        for fy in (-0.42, 0.42):
            fan_x = side_sign * (tw / 2 + 0.65)
            add_cylinder_between(
                bm,
                (fan_x, fy, tank_z0 + 0.10),
                (fan_x, fy, tank_z0 + 0.28),
                0.28, segs=14, mat_idx=9,
            )

    # 4. Prominent Cylindrical White/Silver Horizontal Conservator Oil Tank Mounted High on Brackets
    cons_z = tank_z0 + th + 1.25
    cons_y = 0.48
    cons_len = 3.10
    cons_r = 0.52
    # Main horizontal cylinder along X
    add_cylinder_between(
        bm,
        (-cons_len / 2, cons_y, cons_z),
        (cons_len / 2, cons_y, cons_z),
        cons_r, segs=24, mat_idx=4,
    )
    # Domed end caps & end-flange rings
    for s_end in (-1.0, 1.0):
        add_cylinder_between(
            bm,
            (s_end * (cons_len / 2), cons_y, cons_z),
            (s_end * (cons_len / 2 + 0.12), cons_y, cons_z),
            cons_r * 0.88, segs=20, mat_idx=4,
        )
    # Magnetic oil-level sight-gauge dial on right/front end
    add_cylinder_between(
        bm,
        (cons_len / 2 + 0.11, cons_y, cons_z),
        (cons_len / 2 + 0.17, cons_y, cons_z),
        0.18, segs=16, mat_idx=9,
    )
    add_cylinder_between(
        bm,
        (cons_len / 2 + 0.17, cons_y, cons_z),
        (cons_len / 2 + 0.19, cons_y, cons_z),
        0.15, segs=16, mat_idx=4,
    )
    # Steel A-frame support brackets holding conservator tank high above main tank
    for bx in (-1.05, 1.05):
        add_strut(bm, (bx, cons_y - 0.35, tank_z0 + th + 0.06), (bx, cons_y - 0.12, cons_z - cons_r + 0.06), width=0.065, mat_idx=2)
        add_strut(bm, (bx, cons_y + 0.35, tank_z0 + th + 0.06), (bx, cons_y + 0.12, cons_z - cons_r + 0.06), width=0.065, mat_idx=2)
        add_strut(bm, (bx, cons_y - 0.44, cons_z - cons_r * 0.85), (bx, cons_y + 0.44, cons_z - cons_r * 0.85), width=0.065, mat_idx=2)
    # Buchholz relay inclined feed pipe from main tank to conservator
    add_cylinder_between(bm, (-0.35, 0.25, tank_z0 + th + 0.05), (-0.35, cons_y, cons_z - cons_r + 0.05), 0.055, segs=10, mat_idx=3)
    # Silica-gel breather pipe & glass/blue canister hanging down on left side
    add_cylinder_between(bm, (-cons_len / 2 + 0.25, cons_y - 0.15, cons_z - cons_r), (-cons_len / 2 + 0.25, -td / 2 - 0.16, tank_z0 + 1.8), 0.022, segs=8, mat_idx=2)
    add_cylinder_between(bm, (-cons_len / 2 + 0.25, -td / 2 - 0.16, tank_z0 + 1.50), (-cons_len / 2 + 0.25, -td / 2 - 0.16, tank_z0 + 1.82), 0.065, segs=12, mat_idx=6)
    # Explosion vent / pressure-relief gooseneck pipe rising above tank
    add_cylinder_between(bm, (1.35, 0.15, tank_z0 + th + 0.05), (1.55, 0.15, cons_z + 0.65), 0.075, segs=12, mat_idx=3)
    add_cylinder_between(bm, (1.55, 0.15, cons_z + 0.65), (1.82, 0.15, cons_z + 0.42), 0.070, segs=12, mat_idx=3)

    # 5. Angled Brown-Ceramic Ribbed HV Bushing Insulators (3 HV + 3 MV + 1 Neutral)
    hv_local_tips = []
    for bx in (-1.15, 0.0, 1.15):
        # Conical steel bushing turret on top cover
        turret_base = Vector((bx, -0.45, tank_z0 + th + 0.05))
        bushing_dir = Vector((bx * 0.08, -0.26, 1.0)).normalized()
        turret_top = turret_base + bushing_dir * 0.48
        add_cylinder_between(bm, turret_base, turret_top, 0.19, segs=14, mat_idx=3)
        # Tall ribbed brown porcelain HV bushing (2.25m)
        add_revolved_insulator(
            bm,
            turret_top,
            bushing_dir,
            length=2.25,
            core_radius=0.085,
            shed_radius=0.195,
            num_sheds=18,
            segs=16,
            mat_idx_porcelain=5,
            mat_idx_metal=6,
        )
        tip = turret_top + bushing_dir * 2.32
        hv_local_tips.append(tip)
        # Aluminum corona ring / terminal palm at tip
        add_cylinder_between(bm, tip - bushing_dir * 0.08, tip + bushing_dir * 0.04, 0.12, segs=14, mat_idx=6)

    # 3 Secondary MV Bushings angled toward rear (+Y)
    for bx in (-0.95, 0.0, 0.95):
        base = Vector((bx, 0.58, tank_z0 + th + 0.05))
        bdir = Vector((0.0, 0.32, 1.0)).normalized()
        add_revolved_insulator(
            bm, base, bdir, length=1.25, core_radius=0.065, shed_radius=0.145, num_sheds=10, segs=14,
            mat_idx_porcelain=5, mat_idx_metal=6,
        )

    # 6. Adjacent Pale-Grey Steel Marshalling / Control Cabinet
    cab_x, cab_y = -2.45, -2.05
    add_box(bm, (cab_x, cab_y, 0.20), (1.05, 0.72, 0.40), mat_idx=0)  # Concrete base
    add_box(bm, (cab_x, cab_y, 1.12), (0.92, 0.56, 1.44), mat_idx=7)  # Cabinet enclosure
    # Sloped rain hood
    add_box(bm, (cab_x, cab_y, 1.88), (0.98, 0.64, 0.06), rot_euler=(0.08, 0.0, 0.0), mat_idx=7)
    # Recessed door panel seam & handle
    add_box(bm, (cab_x, cab_y - 0.285, 1.12), (0.82, 0.02, 1.30), mat_idx=7)
    add_box(bm, (cab_x + 0.34, cab_y - 0.305, 1.12), (0.04, 0.04, 0.18), mat_idx=9)
    # Conduit pipes connecting cabinet to transformer & cable trench
    add_cylinder_between(bm, (cab_x + 0.42, cab_y + 0.15, 0.65), (-tw / 2, -0.75, 0.85), 0.032, segs=8, mat_idx=2)
    add_cylinder_between(bm, (cab_x, cab_y - 0.10, 0.40), (cab_x, cab_y - 0.85, 0.10), 0.035, segs=8, mat_idx=2)

    # 7. Bright Orange-Red Fire-Sand / Safety Box beside the transformer
    if include_fire_box:
        fx, fy = 2.45, -2.10
        # Steel leg stand
        for lx in (-0.36, 0.36):
            for ly in (-0.24, 0.24):
                add_strut(bm, (fx + lx, fy + ly, 0.0), (fx + lx, fy + ly, 0.32), width=0.04, mat_idx=9)
        # Main orange-red box body
        add_box(bm, (fx, fy, 0.68), (0.86, 0.58, 0.72), mat_idx=8)
        # Sloped rain lid
        add_box(bm, (fx, fy, 1.07), (0.92, 0.64, 0.06), rot_euler=(0.10, 0.0, 0.0), mat_idx=8)

    obj = finalize_mesh(name, bm, mat_list, uv_scale=0.6, collection=collection)
    obj.location = Vector(location)
    obj.rotation_euler = (0.0, 0.0, rot_z)

    # Add crisp "FIRE SAND" stencil decal plate on front of fire-sand box
    if include_fire_box and "fire_sign" in mats:
        sbm = bmesh.new()
        v0 = sbm.verts.new((-0.34, 0.0, -0.17))
        v1 = sbm.verts.new((0.34, 0.0, -0.17))
        v2 = sbm.verts.new((0.34, 0.0, 0.17))
        v3 = sbm.verts.new((-0.34, 0.0, 0.17))
        f = sbm.faces.new((v0, v1, v2, v3))
        uv = sbm.loops.layers.uv.verify()
        uvs = [(0, 0), (1, 0), (1, 1), (0, 1)]
        for loop, coord in zip(f.loops, uvs):
            loop[uv].uv = coord
        smesh = bpy.data.meshes.new(f"{name}_FireStencil")
        sbm.to_mesh(smesh)
        sbm.free()
        smesh.materials.append(mats["fire_sign"])
        sobj = bpy.data.objects.new(f"{name}_FireStencil", smesh)
        sobj.parent = obj
        sobj.location = (2.45, -2.405, 0.70)
        (collection or bpy.context.scene.collection).objects.link(sobj)

    # Compute world-space HV bushing tip positions
    wm = Matrix.Translation(Vector(location)) @ Matrix.Rotation(rot_z, 4, "Z")
    return [wm @ p for p in hv_local_tips]


def build_h_frame_gantry_row(
    name: str,
    y_pos: float,
    x_cols: list,
    beam_z: float,
    col_h: float,
    spire_h: float,
    mats: dict,
    collection=None,
):
    """Build a continuous galvanized steel open-lattice H-frame gantry portal row with lightning spires."""
    bm = bmesh.new()
    mat_list = [mats["galv_steel"], mats["concrete"], mats["porcelain_brown"], mats["aluminum"]]

    spire_tips = []
    for xc in x_cols:
        # Concrete pedestal footing + steel baseplate
        add_box(bm, (xc, y_pos, 0.24), (1.15, 1.15, 0.48), mat_idx=1)
        add_box(bm, (xc, y_pos, 0.50), (0.86, 0.86, 0.04), mat_idx=0)
        # Main open-lattice vertical tower column
        add_lattice_column(bm, (xc, y_pos, 0.52), col_h, w_bot=0.72, w_top=0.58, bays=13, mat_idx=0)
        # Slender tapered lightning-arrester lattice spire rising above column
        add_lattice_column(bm, (xc, y_pos, 0.52 + col_h), spire_h, w_bot=0.58, w_top=0.08, bays=7, chord_w=0.045, brace_w=0.026, mat_idx=0)
        # Lightning rod tip
        tip_z = 0.52 + col_h + spire_h + 0.65
        add_cylinder_between(bm, (xc, y_pos, 0.52 + col_h + spire_h), (xc, y_pos, tip_z), 0.018, segs=8, mat_idx=3)
        spire_tips.append(Vector((xc, y_pos, tip_z)))

    # Horizontal lattice crossbeams connecting adjacent columns
    for i in range(len(x_cols) - 1):
        x0, x1 = x_cols[i], x_cols[i + 1]
        span = abs(x1 - x0)
        bays = max(10, int(span / 0.82))
        add_lattice_beam(
            bm,
            (x0, y_pos, beam_z),
            (x1, y_pos, beam_z),
            width=0.62,
            height=0.66,
            bays=bays,
            mat_idx=0,
        )
        # Hang 3-phase vertical suspension insulator strings per bay
        for frac in (0.24, 0.50, 0.76):
            sx = x0 + (x1 - x0) * frac
            add_revolved_insulator(
                bm,
                (sx, y_pos, beam_z - 0.34),
                (0, 0, -1),
                length=1.45,
                core_radius=0.055,
                shed_radius=0.145,
                num_sheds=10,
                segs=14,
                mat_idx_porcelain=2,
                mat_idx_metal=3,
            )

    finalize_mesh(name, bm, mat_list, uv_scale=1.2, collection=collection)
    return spire_tips


def build_a_frame_gantry_row(
    name: str,
    y_pos: float,
    x_cols: list,
    beam_z: float,
    mats: dict,
    collection=None,
):
    """Build rear A-frame angled galvanized lattice portals for outgoing transmission take-off."""
    bm = bmesh.new()
    mat_list = [mats["galv_steel"], mats["concrete"], mats["porcelain_brown"], mats["aluminum"]]
    peak_z = beam_z + 1.8
    leg_spread = 1.65

    spire_tips = []
    for xc in x_cols:
        for sy in (-leg_spread, leg_spread):
            add_box(bm, (xc, y_pos + sy, 0.22), (0.95, 0.95, 0.44), mat_idx=1)
            add_a_frame_leg(bm, (xc, y_pos + sy, 0.44), (xc, y_pos, peak_z), w_bot=0.52, w_top=0.30, bays=11, mat_idx=0)
        # Tall lightning spire atop A-frame apex
        spire_h = 3.2
        add_lattice_column(bm, (xc, y_pos, peak_z), spire_h, w_bot=0.32, w_top=0.06, bays=5, chord_w=0.038, brace_w=0.022, mat_idx=0)
        spire_tips.append(Vector((xc, y_pos, peak_z + spire_h)))

    for i in range(len(x_cols) - 1):
        x0, x1 = x_cols[i], x_cols[i + 1]
        add_lattice_beam(bm, (x0, y_pos, beam_z), (x1, y_pos, beam_z), width=0.55, height=0.58, bays=14, mat_idx=0)
        for frac in (0.24, 0.50, 0.76):
            sx = x0 + (x1 - x0) * frac
            add_revolved_insulator(
                bm, (sx, y_pos, beam_z - 0.30), (0, 0, -1), length=1.35,
                core_radius=0.055, shed_radius=0.14, num_sheds=10, segs=12,
                mat_idx_porcelain=2, mat_idx_metal=3,
            )

    finalize_mesh(name, bm, mat_list, uv_scale=1.2, collection=collection)
    return spire_tips


def make_post_insulator_tripod_mesh(name: str, mats: dict) -> bpy.types.Mesh:
    """Reusable high-detail galvanized tripod stand + tall ribbed porcelain post insulator."""
    bm = bmesh.new()
    # 0: concrete, 1: galv_steel, 2: porcelain_brown, 3: aluminum
    add_box(bm, (0, 0, 0.16), (0.85, 0.85, 0.32), mat_idx=0)
    top_z = 2.45
    # 3 tripod angled galvanized legs + horizontal braces
    for i in range(3):
        ang = math.radians(i * 120 + 30)
        b_pt = Vector((0.32 * math.cos(ang), 0.32 * math.sin(ang), 0.32))
        t_pt = Vector((0.12 * math.cos(ang), 0.12 * math.sin(ang), top_z))
        add_strut(bm, b_pt, t_pt, width=0.052, mat_idx=1)
        ang2 = math.radians(((i + 1) % 3) * 120 + 30)
        for frac in (0.35, 0.70):
            pA = b_pt.lerp(t_pt, frac)
            b2 = Vector((0.32 * math.cos(ang2), 0.32 * math.sin(ang2), 0.32))
            t2 = Vector((0.12 * math.cos(ang2), 0.12 * math.sin(ang2), top_z))
            pB = b2.lerp(t2, frac)
            add_strut(bm, pA, pB, width=0.032, mat_idx=1)
    # Mounting plate
    add_box(bm, (0, 0, top_z + 0.03), (0.34, 0.34, 0.05), mat_idx=1)
    # Tall ribbed brown porcelain post insulator
    add_revolved_insulator(
        bm, (0, 0, top_z + 0.05), (0, 0, 1), length=1.85,
        core_radius=0.068, shed_radius=0.148, num_sheds=14, segs=14,
        mat_idx_porcelain=2, mat_idx_metal=3,
    )
    # Top aluminum busbar saddle clamp
    add_box(bm, (0, 0, top_z + 1.96), (0.20, 0.12, 0.10), mat_idx=3)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    apply_box_uv(bm, scale=1.0)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for m in (mats["concrete"], mats["galv_steel"], mats["porcelain_brown"], mats["aluminum"]):
        mesh.materials.append(m)
    return mesh


def make_circuit_breaker_mesh(name: str, mats: dict) -> bpy.types.Mesh:
    """Reusable high-detail 3-phase HV live-tank SF6 circuit breaker bay on galvanized frame."""
    bm = bmesh.new()
    # 0: concrete, 1: galv_steel, 2: porcelain_brown, 3: aluminum, 4: cabinet_pale
    add_box(bm, (0, 0, 0.15), (3.8, 1.15, 0.30), mat_idx=0)
    # Galvanized steel H-frame base support
    frame_z = 2.15
    for lx in (-1.55, 0.0, 1.55):
        for ly in (-0.36, 0.36):
            add_strut(bm, (lx, ly, 0.30), (lx, ly, frame_z), width=0.068, mat_idx=1)
        add_strut(bm, (lx, -0.36, 1.25), (lx, 0.36, 1.25), width=0.045, mat_idx=1)
    add_strut(bm, (-1.65, -0.36, frame_z), (1.65, -0.36, frame_z), width=0.085, mat_idx=1)
    add_strut(bm, (-1.65, 0.36, frame_z), (1.65, 0.36, frame_z), width=0.085, mat_idx=1)
    add_strut(bm, (-1.55, -0.36, 0.45), (0.0, -0.36, frame_z - 0.1), width=0.04, mat_idx=1)
    add_strut(bm, (1.55, -0.36, 0.45), (0.0, -0.36, frame_z - 0.1), width=0.04, mat_idx=1)

    # 3 phase T-head live-tank SF6 breaker columns
    for px in (-1.40, 0.0, 1.40):
        add_box(bm, (px, 0, frame_z + 0.05), (0.38, 0.80, 0.08), mat_idx=1)
        # Vertical support porcelain column
        add_revolved_insulator(
            bm, (px, 0, frame_z + 0.09), (0, 0, 1), length=1.80,
            core_radius=0.095, shed_radius=0.185, num_sheds=14, segs=14,
            mat_idx_porcelain=2, mat_idx_metal=3,
        )
        # Aluminum gearhead junction housing
        head_z = frame_z + 2.02
        add_box(bm, (px, 0, head_z), (0.34, 0.38, 0.30), mat_idx=3)
        # Twin horizontal/angled interrupter chambers (T-head)
        for sy in (-1.0, 1.0):
            add_revolved_insulator(
                bm, (px, sy * 0.18, head_z), (0, sy, 0.12), length=0.92,
                core_radius=0.085, shed_radius=0.155, num_sheds=8, segs=12,
                mat_idx_porcelain=2, mat_idx_metal=3,
            )

    # Pale-grey operating mechanism cabinet mounted under center phase
    add_box(bm, (0.0, -0.46, 1.15), (0.68, 0.42, 0.96), mat_idx=4)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    apply_box_uv(bm, scale=1.0)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for m in (mats["concrete"], mats["galv_steel"], mats["porcelain_brown"], mats["aluminum"], mats["cabinet_pale"]):
        mesh.materials.append(m)
    return mesh


def make_disconnect_switch_mesh(name: str, mats: dict) -> bpy.types.Mesh:
    """Reusable 3-phase center-break HV disconnect switch (isolator) on galvanized stand."""
    bm = bmesh.new()
    # 0: concrete, 1: galv_steel, 2: porcelain_brown, 3: aluminum, 4: cabinet_pale
    add_box(bm, (0, 0, 0.14), (3.8, 1.65, 0.28), mat_idx=0)
    stand_z = 2.25
    for lx in (-1.50, 1.50):
        for ly in (-0.60, 0.60):
            add_strut(bm, (lx, ly, 0.28), (lx, ly, stand_z), width=0.062, mat_idx=1)
        add_strut(bm, (lx, -0.60, 0.40), (lx, 0.60, stand_z - 0.1), width=0.036, mat_idx=1)
        add_strut(bm, (lx, 0.60, 0.40), (lx, -0.60, stand_z - 0.1), width=0.036, mat_idx=1)
    add_strut(bm, (-1.65, -0.60, stand_z), (1.65, -0.60, stand_z), width=0.075, mat_idx=1)
    add_strut(bm, (-1.65, 0.60, stand_z), (1.65, 0.60, stand_z), width=0.075, mat_idx=1)

    for px in (-1.35, 0.0, 1.35):
        add_box(bm, (px, 0, stand_z + 0.04), (0.20, 1.35, 0.08), mat_idx=1)
        for sy in (-0.52, 0.52):
            add_revolved_insulator(
                bm, (px, sy, stand_z + 0.08), (0, 0, 1), length=1.55,
                core_radius=0.062, shed_radius=0.135, num_sheds=12, segs=12,
                mat_idx_porcelain=2, mat_idx_metal=3,
            )
        # Horizontal aluminum contact blade spanning between twin post insulators
        blade_z = stand_z + 1.72
        add_cylinder_between(bm, (px, -0.52, blade_z), (px, 0.52, blade_z), 0.026, segs=8, mat_idx=3)
    # Operating shaft & pale-grey actuator box on side
    add_cylinder_between(bm, (1.65, 0, 1.1), (1.65, 0, stand_z + 0.05), 0.022, segs=8, mat_idx=1)
    add_box(bm, (1.65, 0, 1.05), (0.34, 0.34, 0.52), mat_idx=4)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    apply_box_uv(bm, scale=1.0)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for m in (mats["concrete"], mats["galv_steel"], mats["porcelain_brown"], mats["aluminum"], mats["cabinet_pale"]):
        mesh.materials.append(m)
    return mesh


def build_switchyard_ground_and_trenches(mats: dict, collection=None):
    """
    Build expansive pale-grey crushed-granite gravel switchyard floor,
    recessed concrete cable trenches with bevelled precast cover slabs,
    concrete yard perimeter curb, and surrounding rolling Harare Highveld dry golden grass hill.
    """
    # 1. Pale Grey Crushed-Granite Gravel Switchyard Floor (64m x 52m)
    bm = bmesh.new()
    res = bmesh.ops.create_grid(bm, x_segments=48, y_segments=40, size=1.0)
    rng = random.Random(42)
    for v in bm.verts:
        v.co.x *= 32.0
        v.co.y = v.co.y * 26.0 + 4.0  # Y from -22 to +30
        # Subtle realistic compacted gravel micro-undulation
        v.co.z = rng.uniform(-0.014, 0.014)
    obj_yard = finalize_mesh("Switchyard_Gravel_Floor", bm, [mats["gravel_pale"]], uv_scale=0.38, collection=collection)

    # 2. Recessed Concrete Cable Trenches with Precast Cover Slabs
    tbm = bmesh.new()
    # 0: concrete, 1: dark_steel (shadow gap interior)

    def add_trench_run(p0, p1, width=0.82):
        v0, v1 = Vector(p0), Vector(p1)
        vec = v1 - v0
        length = vec.length
        ang = math.atan2(vec.y, vec.x)
        # Dark recessed interior trough
        mid = (v0 + v1) * 0.5
        add_box(tbm, (mid.x, mid.y, 0.015), (length, width - 0.14, 0.04), rot_euler=(0, 0, ang), mat_idx=0)
        # Side concrete lip curbs
        perp = Vector((-math.sin(ang), math.cos(ang), 0))
        for side in (-1.0, 1.0):
            c = mid + perp * (side * (width * 0.5 - 0.05))
            add_box(tbm, (c.x, c.y, 0.045), (length, 0.10, 0.11), rot_euler=(0, 0, ang), mat_idx=0)
        # Individual bevelled precast concrete cover slabs with 2.5cm joints
        slab_len = 0.96
        n_slabs = max(1, int(length / 1.0))
        actual_step = length / n_slabs
        dir_v = vec.normalized()
        for i in range(n_slabs):
            sc = v0 + dir_v * ((i + 0.5) * actual_step)
            add_box(
                tbm,
                (sc.x, sc.y, 0.075),
                (min(slab_len, actual_step - 0.03), width - 0.16, 0.065),
                rot_euler=(0, 0, ang),
                mat_idx=0,
            )

    # Main east-west spine cable trench across front of transformers
    add_trench_run((-24.0, -5.2, 0.0), (24.0, -5.2, 0.0), width=0.92)
    # Secondary east-west cable trench behind transformers
    add_trench_run((-22.0, 7.6, 0.0), (22.0, 7.6, 0.0), width=0.78)
    # Branch trenches into hero transformers & breaker bays
    for bx in (-14.0, -7.2, 0.0, 7.2, 14.0):
        add_trench_run((bx, -10.5, 0.0), (bx, 13.5, 0.0), width=0.68)

    finalize_mesh("Concrete_Cable_Trenches", tbm, [mats["concrete"], mats["dark_steel"]], uv_scale=0.65, collection=collection)

    # 3. Rolling Harare Highveld Dry Golden Grass Hill Beyond the Yard
    hbm = bmesh.new()
    bmesh.ops.create_grid(hbm, x_segments=64, y_segments=48, size=1.0)
    for v in hbm.verts:
        x = v.co.x * 135.0
        y = v.co.y * 95.0 + 38.0  # Extends far behind yard up to Y=+133
        v.co.x = x
        v.co.y = y
        # Keep flat slightly below gravel inside the switchyard footprint
        if -33.0 <= x <= 33.0 and -23.0 <= y <= 27.5:
            z = -0.18
        else:
            # Smoothly rise into a natural Harare Highveld rolling hill behind & beside the yard
            dy = max(0.0, y - 27.5)
            dx = max(0.0, abs(x) - 33.0)
            dist = math.hypot(dy, dx * 0.45)
            hill = 0.0
            if dy > 0:
                hill += 10.5 * (1.0 - math.exp(-dy / 48.0))
                hill += 2.6 * math.sin(x * 0.045 + 0.6) * min(1.0, dy / 22.0)
                hill += 1.4 * math.cos(y * 0.06 - x * 0.03) * min(1.0, dy / 18.0)
            else:
                hill += 1.8 * (1.0 - math.exp(-dx / 30.0)) + 0.6 * math.sin(y * 0.08)
            z = -0.15 + hill
        v.co.z = z
    finalize_mesh("Highveld_Dry_Grass_Hill", hbm, [mats["highveld_grass"]], uv_scale=0.14, collection=collection)


def build_perimeter_fence_and_zesa_signs(mats: dict, collection=None):
    """Build galvanized security palisade/chain-link fence with barbed-wire Y-top and ZESA warning signs."""
    bm = bmesh.new()
    # 0: galv_steel, 1: concrete
    fence_h = 2.55

    def add_fence_segment(p0, p1, post_step=2.6):
        v0, v1 = Vector(p0), Vector(p1)
        vec = v1 - v0
        length = vec.length
        dir_v = vec.normalized()
        perp = Vector((-dir_v.y, dir_v.x, 0.0))
        n_posts = max(2, int(length / post_step) + 1)

        # Horizontal rails (bottom, mid, top)
        for rz in (0.28, 1.32, fence_h - 0.12):
            add_strut(bm, v0 + Vector((0, 0, rz)), v1 + Vector((0, 0, rz)), width=0.036, mat_idx=0)
        # 3 strands of top barbed wire on angled Y-overhang
        for bz, boff in ((fence_h + 0.14, 0.14), (fence_h + 0.28, 0.26), (fence_h + 0.42, 0.38)):
            add_cylinder_between(bm, v0 + perp * boff + Vector((0, 0, bz)), v1 + perp * boff + Vector((0, 0, bz)), 0.008, segs=6, mat_idx=0)

        # Vertical galvanized posts + palisade pales
        for i in range(n_posts):
            t = i / (n_posts - 1)
            pt = v0.lerp(v1, t)
            add_box(bm, (pt.x, pt.y, 0.10), (0.24, 0.24, 0.20), mat_idx=1)
            add_strut(bm, pt, pt + Vector((0, 0, fence_h)), width=0.068, mat_idx=0)
            # Angled security overhang crank
            add_strut(bm, pt + Vector((0, 0, fence_h)), pt + perp * 0.40 + Vector((0, 0, fence_h + 0.45)), width=0.038, mat_idx=0)

        # Vertical palisade pales spaced every 0.28m
        n_pales = int(length / 0.28)
        for k in range(1, n_pales):
            pt = v0.lerp(v1, k / n_pales)
            add_strut(bm, pt + Vector((0, 0, 0.08)), pt + Vector((0, 0, fence_h + 0.05)), width=0.022, mat_idx=0)

    # Rear, left, right, and foreground-right security fence runs (leave camera clear on front-left)
    add_fence_segment((-28.0, 24.5, 0.0), (28.0, 24.5, 0.0))
    add_fence_segment((-28.0, -14.5, 0.0), (-28.0, 24.5, 0.0))
    add_fence_segment((28.0, -14.5, 0.0), (28.0, 24.5, 0.0))
    # Foreground perimeter fence along front-right & front-left (angled/placed cleanly to frame the yard)
    add_fence_segment((3.4, -13.2, 0.0), (28.0, -13.2, 0.0))
    add_fence_segment((-28.0, -14.5, 0.0), (-15.5, -14.5, 0.0))

    finalize_mesh("Perimeter_Security_Fence", bm, [mats["galv_steel"], mats["concrete"]], uv_scale=1.0, collection=collection)

    # Mount crisp Yellow/Black ZESA "DANGER HIGH VOLTAGE" Warning Signs
    def add_zesa_sign_board(sname, pos, rot_z, w=1.05, h=0.78):
        # Galvanized steel backing plate
        bbm = bmesh.new()
        add_box(bbm, (0, 0.02, 0), (w + 0.04, 0.03, h + 0.04), mat_idx=0)
        bobj = finalize_mesh(f"{sname}_Backing", bbm, [mats["galv_steel"]], collection=collection)
        bobj.location = Vector(pos)
        bobj.rotation_euler = (0.0, 0.0, rot_z)

        # Front sign face with exact 0..1 UVs
        sbm = bmesh.new()
        hw, hh = w * 0.5, h * 0.5
        v0 = sbm.verts.new((-hw, 0.0, -hh))
        v1 = sbm.verts.new((hw, 0.0, -hh))
        v2 = sbm.verts.new((hw, 0.0, hh))
        v3 = sbm.verts.new((-hw, 0.0, hh))
        f = sbm.faces.new((v0, v1, v2, v3))
        uv = sbm.loops.layers.uv.verify()
        for loop, c in zip(f.loops, [(0, 0), (1, 0), (1, 1), (0, 1)]):
            loop[uv].uv = c
        mesh = bpy.data.meshes.new(sname)
        sbm.to_mesh(mesh)
        sbm.free()
        mesh.materials.append(mats["zesa_sign"])
        sobj = bpy.data.objects.new(sname, mesh)
        sobj.location = Vector(pos)
        sobj.rotation_euler = (0.0, 0.0, rot_z)
        (collection or bpy.context.scene.collection).objects.link(sobj)

    # Prominent yellow/black ZESA "DANGER HIGH VOLTAGE" signs:
    # 1) Mounted cleanly on the foreground center lattice gantry column facing camera
    add_zesa_sign_board("ZESA_Warning_Sign_CenterGantry", (-1.0, -3.02, 2.45), math.radians(8), w=1.24, h=0.92)
    # 2) Mounted on perimeter security fence at foreground-right
    add_zesa_sign_board("ZESA_Warning_Sign_Fence", (4.6, -13.28, 1.85), math.radians(-16), w=1.28, h=0.96)


# ---------------------------------------------------------------------------
# Poly Haven CC0 Indigenous Highveld Foliage Import & Scattering
# ---------------------------------------------------------------------------
def import_polyhaven_foliage_template(asset_id: str, gltf_path: Path) -> list:
    """Import a Poly Haven glTF foliage model and return its mesh objects (unlinked from scene for instancing)."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(gltf_path))
    new_objs = [o for o in bpy.data.objects if o not in before]
    mesh_objs = [o for o in new_objs if o.type == "MESH"]
    # Remove empties/parents after baking world transforms into meshes
    for o in mesh_objs:
        mat_w = o.matrix_world.copy()
        o.parent = None
        o.matrix_world = mat_w
        # Unlink template from active scene so only scattered instances appear
        for col in list(o.users_collection):
            col.objects.unlink(o)
    for o in new_objs:
        if o.type != "MESH":
            bpy.data.objects.remove(o, do_unlink=True)
    return mesh_objs


def scatter_highveld_foliage(foliage_templates: dict, collection=None):
    """Scatter authentic Harare Highveld indigenous msasa/acacia trees and bush beyond the switchyard."""
    rng = random.Random(2026)

    def hill_z(x, y):
        dy = max(0.0, y - 27.5)
        dx = max(0.0, abs(x) - 33.0)
        hill = 0.0
        if dy > 0:
            hill += 10.5 * (1.0 - math.exp(-dy / 48.0))
            hill += 2.6 * math.sin(x * 0.045 + 0.6) * min(1.0, dy / 22.0)
            hill += 1.4 * math.cos(y * 0.06 - x * 0.03) * min(1.0, dy / 18.0)
        else:
            hill += 1.8 * (1.0 - math.exp(-dx / 30.0)) + 0.6 * math.sin(y * 0.08)
        return -0.18 + hill

    def place_instance(template_objs, x, y, scale, rot_z, tag):
        z = hill_z(x, y)
        for idx, tmpl in enumerate(template_objs):
            inst = bpy.data.objects.new(f"{tag}_{idx}", tmpl.data)
            inst.location = (x, y, z)
            inst.rotation_euler = (0.0, 0.0, rot_z)
            inst.scale = (scale, scale, scale * rng.uniform(0.92, 1.12))
            (collection or bpy.context.scene.collection).objects.link(inst)

    # Dense green Highveld msasa/acacia bush treeline along rear hill (Y = 28..72)
    tree_spots = [
        (-36, 32, 2.3), (-29, 30, 2.0), (-22, 33, 2.5), (-14, 31, 2.1), (-6, 35, 2.6),
        (3, 30, 2.2), (11, 34, 2.4), (19, 31, 2.1), (27, 33, 2.5), (36, 31, 2.3),
        (-42, 45, 2.8), (-31, 48, 2.6), (-18, 44, 2.9), (-4, 49, 2.7), (9, 46, 2.8),
        (23, 47, 2.5), (35, 44, 2.7), (46, 42, 2.6),
        (-35, 16, 2.1), (-37, 4, 2.2), (35, 18, 2.3), (37, 6, 2.0),
    ]
    tall_keys = [k for k in ("shrub_01", "shrub_02", "shrub_04") if foliage_templates.get(k)]
    if tall_keys:
        for i, (tx, ty, sc) in enumerate(tree_spots):
            key = tall_keys[i % len(tall_keys)]
            place_instance(
                foliage_templates[key],
                tx + rng.uniform(-1.5, 1.5),
                ty + rng.uniform(-1.5, 1.5),
                sc * rng.uniform(1.55, 2.25),
                rng.uniform(0, 6.28),
                f"Highveld_MsasaBush_{i}",
            )

    # Indigenous Highveld shrubs & wild rooibos bush along fence & golden hill slopes
    bush_keys = [k for k in ("shrub_01", "shrub_02", "shrub_03", "shrub_04", "wild_rooibos_bush") if foliage_templates.get(k)]
    if bush_keys:
        for i in range(68):
            bx = rng.uniform(-46.0, 46.0)
            by = rng.uniform(26.2, 62.0)
            key = bush_keys[i % len(bush_keys)]
            sc = rng.uniform(2.2, 4.2)
            place_instance(foliage_templates[key], bx, by, sc, rng.uniform(0, 6.28), f"Highveld_Bush_{i}")

    # Dense lush overlapping thickets of real Poly Haven CC0 foliage (zero primitive spheres!)
    # Cluster dense leafy shrub_03 + shrub_01 + shrub_04 + wild_rooibos_bush groves along rear fence & hill
    grove_centers = [
        (-36, 28.5), (-28, 27.5), (-20, 29.0), (-12, 27.5), (-4, 29.5),
        (4, 27.8), (12, 28.5), (20, 27.5), (28, 29.0), (36, 28.0),
        (-32, 38.0), (-18, 41.0), (-5, 39.5), (9, 41.5), (22, 39.0), (34, 40.5),
    ]
    dense_keys = [k for k in ("shrub_03", "shrub_01", "shrub_04", "wild_rooibos_bush") if foliage_templates.get(k)]
    if dense_keys:
        for g_idx, (gx, gy) in enumerate(grove_centers):
            for sub in range(5):
                key = dense_keys[(g_idx + sub) % len(dense_keys)]
                ox = gx + rng.uniform(-3.2, 3.2)
                oy = gy + rng.uniform(-2.2, 2.8)
                sc = rng.uniform(3.2, 5.2) if key == "shrub_03" else rng.uniform(2.6, 4.4)
                place_instance(foliage_templates[key], ox, oy, sc, rng.uniform(0, 6.28), f"Highveld_Grove_{g_idx}_{sub}")

# ---------------------------------------------------------------------------
# World Lighting, Camera & Cycles Render Setup
# ---------------------------------------------------------------------------
def setup_world_and_lighting(hdri_path: Path):
    scene = bpy.context.scene
    world = bpy.data.worlds.new("Harare_Highveld_World")
    scene.world = world
    world.use_nodes = True
    nt = world.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputWorld")
    bg = nt.nodes.new("ShaderNodeBackground")
    env = nt.nodes.new("ShaderNodeTexEnvironment")
    mapping = nt.nodes.new("ShaderNodeMapping")
    coord = nt.nodes.new("ShaderNodeTexCoord")

    env.image = load_image_cached(hdri_path, "Linear")
    # Rotate HDRI so bright clear Highveld sky & sun shine from front-left/side across transformers
    mapping.inputs["Rotation"].default_value = (0.0, 0.0, math.radians(125.0))
    bg.inputs["Strength"].default_value = 0.88

    nt.links.new(coord.outputs["Generated"], mapping.inputs["Vector"])
    nt.links.new(mapping.outputs["Vector"], env.inputs["Vector"])
    nt.links.new(env.outputs["Color"], bg.inputs["Color"])
    nt.links.new(bg.outputs["Background"], out.inputs["Surface"])

    # Crisp Harare Highveld direct sunlight aligned with HDRI sun
    sun_data = bpy.data.lights.new("Highveld_Sun", type="SUN")
    sun_data.energy = 3.0
    sun_data.color = (1.0, 0.965, 0.90)
    sun_data.angle = math.radians(0.75)
    sun_obj = bpy.data.objects.new("Highveld_Sun", sun_data)
    sun_obj.rotation_euler = (math.radians(48.0), math.radians(14.0), math.radians(-38.0))
    scene.collection.objects.link(sun_obj)


def setup_camera_and_render():
    scene = bpy.context.scene

    # Camera positioned inside/at front edge of switchyard looking slightly up across hero transformers,
    # galvanized H-frame/A-frame lattice forest, switchgear rows, ZESA sign, and Highveld hill
    cam_data = bpy.data.cameras.new("Main_Camera")
    cam_data.lens = 28.0
    cam_data.sensor_width = 36.0
    cam_data.clip_start = 0.1
    cam_data.clip_end = 500.0
    cam_obj = bpy.data.objects.new("Main_Camera", cam_data)
    scene.collection.objects.link(cam_obj)

    cam_pos = Vector((-3.6, -17.2, 3.7))
    target = Vector((0.6, 3.8, 3.7))
    direction = (target - cam_pos).normalized()
    cam_obj.location = cam_pos
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam_obj

    # Cycles CPU — Mandatory Settings
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.use_denoising = False
    scene.cycles.samples = 56
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.075
    scene.cycles.adaptive_min_samples = 12
    scene.cycles.max_bounces = 6
    scene.cycles.diffuse_bounces = 2
    scene.cycles.glossy_bounces = 2
    scene.cycles.transmission_bounces = 2
    scene.cycles.transparent_max_bounces = 4
    scene.cycles.caustics_reflective = False
    scene.cycles.caustics_refractive = False
    scene.cycles.sample_clamp_indirect = 8.0
    if hasattr(scene.cycles, "use_light_tree"):
        scene.cycles.use_light_tree = False

    scene.render.resolution_x = 1280
    scene.render.resolution_y = 720
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = str(OUT_PNG)

    # Color management: Filmic Medium High Contrast
    scene.view_settings.view_transform = "Filmic"
    scene.view_settings.look = "Medium High Contrast"
    scene.view_settings.exposure = -0.62


# ---------------------------------------------------------------------------
# Main Scene Assembly
# ---------------------------------------------------------------------------
def build_scene():
    t0 = time.time()
    print("=== LOC-05 Workington ZESA Substation PBR Rebuild ===")

    # 1. Download Poly Haven CC0 2K PBR Textures, HDRI, and Foliage Models
    tex_gravel = download_pbr_texture("gravel_stones", "2k")
    tex_concrete = download_pbr_texture("concrete_floor_worn_001", "2k")
    tex_galv = download_pbr_texture("metal_plate", "2k")
    tex_painted = download_pbr_texture("metal_plate_02", "2k")
    tex_ceramic = download_pbr_texture("ceramic_roof_01", "2k")
    tex_grass = download_pbr_texture("withered_grass", "2k")
    hdri_path = download_hdri("kloofendal_48d_partly_cloudy_puresky", "2k")

    gltf_shrub1 = download_gltf_model("shrub_01", "1k")
    gltf_shrub2 = download_gltf_model("shrub_02", "1k")
    gltf_shrub3 = download_gltf_model("shrub_03", "1k")
    gltf_shrub4 = download_gltf_model("shrub_04", "1k")
    gltf_rooibos = download_gltf_model("wild_rooibos_bush", "1k")

    zesa_sign_path = generate_zesa_warning_sign()
    fire_sign_path = generate_fire_sand_sign()

    # 2. Reset Scene & Build Materials
    clear_scene()
    main_col = bpy.context.scene.collection

    mats = {
        # Pale grey crushed-granite gravel (authentic ZESA Harare switchyard stone)
        "gravel_pale": make_pbr_material(
            "Mat_Gravel_Granite_Pale",
            tex_gravel,
            uv_scale=(1.0, 1.0),
            base_color=(0.36, 0.36, 0.35, 1.0),
            tint_factor=0.24,
            hsv_adjust=(0.5, 0.22, 0.62),
            roughness_base=0.90,
            roughness_scale=0.38,
            normal_strength=1.35,
        ),
        # Slightly darker gravel inside transformer oil-catchment sump
        "gravel_dark": make_pbr_material(
            "Mat_Gravel_Sump_Dark",
            tex_gravel,
            uv_scale=(1.8, 1.8),
            base_color=(0.18, 0.18, 0.18, 1.0),
            tint_factor=0.40,
            hsv_adjust=(0.5, 0.22, 0.42),
            roughness_base=0.88,
            roughness_scale=0.35,
            normal_strength=1.1,
        ),
        # Weathered precast concrete for bund pads, plinths & cable trench cover slabs
        "concrete": make_pbr_material(
            "Mat_Concrete_Weathered",
            tex_concrete,
            uv_scale=(0.8, 0.8),
            base_color=(0.46, 0.45, 0.43, 1.0),
            tint_factor=0.20,
            hsv_adjust=(0.5, 0.55, 0.72),
            roughness_base=0.84,
            roughness_scale=0.40,
            normal_strength=0.85,
        ),
        # Clean silver galvanized steel for open-lattice H-frame/A-frame portals, tripods & fence
        "galv_steel": make_pbr_material(
            "Mat_Galvanized_Steel_Silver",
            tex_galv,
            uv_scale=(1.4, 1.4),
            base_color=(0.64, 0.67, 0.70, 1.0),
            tint_factor=0.65,
            hsv_adjust=(0.5, 0.12, 1.25),
            metallic=0.86,
            roughness_base=0.38,
            roughness_scale=0.28,
            normal_strength=0.35,
        ),
        # Heavy industrial grey/silver painted steel for HV power transformer tank & radiator fins
        "xfmr_grey": make_pbr_material(
            "Mat_Transformer_Steel_Grey",
            tex_painted,
            uv_scale=(1.2, 1.2),
            base_color=(0.33, 0.36, 0.39, 1.0),
            tint_factor=0.74,
            hsv_adjust=(0.5, 0.16, 0.88),
            metallic=0.30,
            roughness_base=0.44,
            roughness_scale=0.30,
            normal_strength=0.28,
        ),
        # Prominent cylindrical white/silver horizontal conservator oil tank enamel
        "conservator_white": make_pbr_material(
            "Mat_Conservator_White_Silver",
            tex_painted,
            uv_scale=(1.0, 1.0),
            base_color=(0.86, 0.88, 0.90, 1.0),
            tint_factor=0.82,
            hsv_adjust=(0.5, 0.10, 1.50),
            metallic=0.22,
            roughness_base=0.28,
            roughness_scale=0.22,
            normal_strength=0.15,
            clearcoat=0.35,
        ),
        # Glazed chestnut-brown ceramic/porcelain ribbed HV bushings & post insulators
        "porcelain_brown": make_pbr_material(
            "Mat_Porcelain_Brown_Glazed",
            tex_ceramic,
            uv_scale=(1.5, 1.5),
            base_color=(0.24, 0.085, 0.042, 1.0),
            tint_factor=0.78,
            hsv_adjust=(0.5, 0.85, 0.65),
            metallic=0.02,
            roughness_base=0.14,
            roughness_scale=0.12,
            normal_strength=0.18,
            clearcoat=0.95,
            clearcoat_roughness=0.06,
        ),
        # Bright bare aluminum for busbars, stranded catenary wires & terminal clamps
        "aluminum": make_pbr_material(
            "Mat_Aluminum_Busbar",
            tex_galv,
            uv_scale=(2.0, 2.0),
            base_color=(0.84, 0.86, 0.88, 1.0),
            tint_factor=0.80,
            metallic=0.95,
            roughness_base=0.26,
            roughness_scale=0.18,
            normal_strength=0.12,
        ),
        # Pale-grey steel marshalling/control cabinets
        "cabinet_pale": make_pbr_material(
            "Mat_Cabinet_Pale_Grey",
            tex_painted,
            uv_scale=(1.0, 1.0),
            base_color=(0.72, 0.75, 0.77, 1.0),
            tint_factor=0.82,
            metallic=0.18,
            roughness_base=0.36,
            roughness_scale=0.20,
            normal_strength=0.14,
        ),
        # Vivid safety orange-red painted steel for fire-sand box
        "fire_red": make_pbr_material(
            "Mat_Fire_Sand_OrangeRed",
            tex_painted,
            uv_scale=(1.0, 1.0),
            base_color=(0.82, 0.14, 0.045, 1.0),
            tint_factor=0.88,
            metallic=0.12,
            roughness_base=0.30,
            roughness_scale=0.18,
            normal_strength=0.14,
            clearcoat=0.45,
        ),
        # Dark painted structural steel (skid rails, fan shrouds, trench shadow)
        "dark_steel": make_pbr_material(
            "Mat_Dark_Steel",
            tex_painted,
            uv_scale=(1.5, 1.5),
            base_color=(0.14, 0.15, 0.17, 1.0),
            tint_factor=0.80,
            metallic=0.65,
            roughness_base=0.48,
            roughness_scale=0.25,
            normal_strength=0.25,
        ),
        # Harare Highveld dry golden grass hill beyond the yard
        "highveld_grass": make_pbr_material(
            "Mat_Highveld_Dry_Grass",
            tex_grass,
            uv_scale=(1.0, 1.0),
            base_color=(0.34, 0.26, 0.10, 1.0),
            tint_factor=0.36,
            hsv_adjust=(0.48, 1.12, 0.56),
            roughness_base=0.94,
            roughness_scale=0.25,
            normal_strength=0.95,
        ),
        "zesa_sign": make_image_sign_material("Mat_ZESA_Warning_Sign", zesa_sign_path),
        "fire_sign": make_image_sign_material("Mat_Fire_Sand_Stencil", fire_sign_path),
    }

    # 3. Ground, Cable Trenches, Highveld Hill
    build_switchyard_ground_and_trenches(mats, collection=main_col)

    # 4. Hero HV Power Transformers on Raised Weathered Concrete Bund Pads
    t1_tips = build_hv_transformer_assembly("HV_Transformer_T1", (-7.2, 2.2, 0.0), 0.0, mats, include_fire_box=True, collection=main_col)
    t2_tips = build_hv_transformer_assembly("HV_Transformer_T2", (7.2, 2.2, 0.0), 0.0, mats, include_fire_box=True, collection=main_col)
    t3_tips = build_hv_transformer_assembly("HV_Transformer_T3_Bg", (-18.5, 11.2, 0.0), 0.0, mats, include_fire_box=False, collection=main_col)

    # 5. Dense Forest of Galvanized Steel Open-Lattice H-Frame & A-Frame Gantry Portals
    x_cols_main = [-21.0, -14.0, -1.0, 14.0, 21.0]
    row1_spires = build_h_frame_gantry_row("Gantry_HFrame_Row1", y_pos=-2.6, x_cols=x_cols_main, beam_z=9.4, col_h=10.6, spire_h=4.6, mats=mats, collection=main_col)
    row2_spires = build_h_frame_gantry_row("Gantry_HFrame_Row2", y_pos=9.8, x_cols=x_cols_main, beam_z=10.0, col_h=11.2, spire_h=4.8, mats=mats, collection=main_col)
    row3_spires = build_a_frame_gantry_row("Gantry_AFrame_Row3", y_pos=19.2, x_cols=[-18.0, -6.0, 6.0, 18.0], beam_z=9.6, mats=mats, collection=main_col)

    # 6. Rows of Tall Vertical Ribbed Porcelain Post Insulators, Circuit Breakers & Disconnect Switches
    post_mesh = make_post_insulator_tripod_mesh("Mesh_Post_Insulator_Tripod", mats)
    breaker_mesh = make_circuit_breaker_mesh("Mesh_HV_Circuit_Breaker", mats)
    switch_mesh = make_disconnect_switch_mesh("Mesh_HV_Disconnect_Switch", mats)

    # Foreground row of 3-phase ribbed porcelain post insulators supporting rigid tubular aluminum busbars
    bus_x_positions = [-13.2, -11.4, -9.6, -3.0, -1.2, 1.2, 3.0, 10.2, 12.0, 13.8]
    for idx, px in enumerate(bus_x_positions):
        for r_idx, py in enumerate((-8.8, 13.8)):
            pobj = bpy.data.objects.new(f"Post_Insulator_{r_idx}_{idx}", post_mesh)
            pobj.location = (px, py, 0.0)
            main_col.objects.link(pobj)

    # Rigid horizontal tubular aluminum busbars spanning across the foreground & rear post insulator rows
    bus_bm = bmesh.new()
    for py in (-8.8, 13.8):
        add_cylinder_between(bus_bm, (-14.5, py, 4.46), (14.5, py, 4.46), 0.042, segs=12, mat_idx=0)
    # 3-phase elevated rigid busbars spanning east-west at Z=5.35 behind Row 1
    for by in (-6.6, -5.9, -5.2):
        add_cylinder_between(bus_bm, (-16.0, by, 5.35), (16.0, by, 5.35), 0.036, segs=10, mat_idx=0)
    finalize_mesh("Aluminum_Tubular_Busbars", bus_bm, [mats["aluminum"]], uv_scale=1.0, collection=main_col)

    # HV Circuit Breakers & Disconnect Switches arranged in electrical bays
    breaker_spots = [(-7.2, -7.2), (7.2, -7.2), (-7.2, 11.8), (7.2, 11.8), (-17.5, -6.8), (17.5, -6.8)]
    for i, (bx, by) in enumerate(breaker_spots):
        bobj = bpy.data.objects.new(f"SF6_Circuit_Breaker_{i}", breaker_mesh)
        bobj.location = (bx, by, 0.0)
        main_col.objects.link(bobj)

    switch_spots = [(-7.2, -10.8), (7.2, -10.8), (-7.2, 16.0), (7.2, 16.0), (0.0, 11.8)]
    for i, (sx, sy) in enumerate(switch_spots):
        sobj = bpy.data.objects.new(f"Disconnect_Switch_{i}", switch_mesh)
        sobj.location = (sx, sy, 0.0)
        main_col.objects.link(sobj)

    # 7. Sagging Catenary Aluminum Overhead Conductors, Droppers & Earth Wires
    wire_col = bpy.data.collections.new("Catenary_Conductors")
    main_col.children.link(wire_col)

    # Overhead 132kV catenary bus spans between Gantry Row 1 -> Row 2 -> Row 3
    phase_xs = [-18.5, -16.2, -14.8, -10.8, -7.5, -4.2, 2.6, 6.5, 10.4, 15.8, 17.5, 19.2]
    for i, wx in enumerate(phase_xs):
        # Row 1 to Row 2 span
        create_catenary_wire(f"Overhead_Span_R1R2_{i}", (wx, -2.6, 7.65), (wx, 9.8, 8.25), sag=0.72, radius=0.022, mat=mats["aluminum"], collection=wire_col)
        # Row 2 to Row 3 span
        if -16.5 <= wx <= 16.5:
            create_catenary_wire(f"Overhead_Span_R2R3_{i}", (wx, 9.8, 8.25), (wx, 19.2, 7.95), sag=0.58, radius=0.022, mat=mats["aluminum"], collection=wire_col)
            # Outgoing transmission lines receding toward Harare Highveld horizon
            create_catenary_wire(f"Outgoing_Line_{i}", (wx, 19.2, 7.95), (wx * 1.15, 42.0, 11.5), sag=1.45, radius=0.020, mat=mats["aluminum"], collection=wire_col)

    # Droppers connecting Hero Transformers T1 & T2 HV bushing tips up to overhead catenary busbars & down to breakers
    for t_idx, tips in enumerate((t1_tips, t2_tips)):
        for p_idx, tip in enumerate(tips):
            # Upward jumper loop to overhead Row 1/2 conductor
            overhead_pt = Vector((tip.x, tip.y - 2.2, 7.75))
            create_catenary_wire(f"Xfmr_Dropper_Up_{t_idx}_{p_idx}", tip, overhead_pt, sag=0.35, radius=0.018, mat=mats["aluminum"], collection=wire_col)
            # Forward jumper to SF6 circuit breaker head
            brk_pt = Vector((tip.x, -6.2, 4.25))
            create_catenary_wire(f"Xfmr_Jumper_Brk_{t_idx}_{p_idx}", tip, brk_pt, sag=0.45, radius=0.018, mat=mats["aluminum"], collection=wire_col)

    # Overhead shield / earth wires connecting lightning-arrester lattice spire tips
    for i in range(len(row1_spires) - 1):
        create_catenary_wire(f"EarthWire_R1_{i}", row1_spires[i], row1_spires[i + 1], sag=0.35, radius=0.012, mat=mats["galv_steel"], collection=wire_col)
    for i in range(len(row2_spires) - 1):
        create_catenary_wire(f"EarthWire_R2_{i}", row2_spires[i], row2_spires[i + 1], sag=0.35, radius=0.012, mat=mats["galv_steel"], collection=wire_col)
    for i in range(min(len(row1_spires), len(row2_spires))):
        create_catenary_wire(f"EarthWire_Cross_{i}", row1_spires[i], row2_spires[i], sag=0.42, radius=0.012, mat=mats["galv_steel"], collection=wire_col)

    # 8. Perimeter Security Fence & Yellow/Black ZESA Warning Signs
    build_perimeter_fence_and_zesa_signs(mats, collection=main_col)

    # 9. Import & Scatter Real Poly Haven CC0 Indigenous Highveld Foliage
    foliage_col = bpy.data.collections.new("Highveld_Foliage")
    main_col.children.link(foliage_col)
    foliage_templates = {
        "shrub_01": import_polyhaven_foliage_template("shrub_01", gltf_shrub1),
        "shrub_02": import_polyhaven_foliage_template("shrub_02", gltf_shrub2),
        "shrub_03": import_polyhaven_foliage_template("shrub_03", gltf_shrub3),
        "shrub_04": import_polyhaven_foliage_template("shrub_04", gltf_shrub4),
        "wild_rooibos_bush": import_polyhaven_foliage_template("wild_rooibos_bush", gltf_rooibos),
    }
    scatter_highveld_foliage(foliage_templates, collection=foliage_col)

    # 10. Lighting, Camera & Cycles CPU Setup
    setup_world_and_lighting(hdri_path)
    setup_camera_and_render()

    # 11. Pack & Export Final GLB
    print(f"[Scene] Built in {time.time() - t0:.1f}s. Packing textures and exporting GLB -> {OUT_GLB}", flush=True)
    try:
        bpy.ops.file.pack_all()
    except Exception as exc:
        print(f"[Warn] pack_all notice: {exc}", flush=True)

    t_exp = time.time()
    bpy.ops.export_scene.gltf(
        filepath=str(OUT_GLB),
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_cameras=False,
        export_lights=False,
    )
    print(f"[Export] GLB written in {time.time() - t_exp:.1f}s ({OUT_GLB.stat().st_size:,} bytes)", flush=True)

    # 12. Render 1280x720 Cycles CPU (56 samples, adaptive sampling, no denoising)
    print("[Render] Starting 1280x720 Cycles CPU (56 samples, no denoising)...", flush=True)
    t_ren = time.time()
    bpy.ops.render.render(write_still=True)
    print(f"[Render] Completed in {time.time() - t_ren:.1f}s -> {OUT_PNG}", flush=True)


if __name__ == "__main__":
    build_scene()
