"""Shared Blender 4.3 PBR, procedural texture, leaf-card foliage, and Cycles AgX helpers for LOC-08 Highlands."""
import math
import os
import random
import tempfile
import bpy
import bmesh
import numpy as np
from mathutils import Vector, Euler, Matrix

REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
PBR_ROOT = os.path.join(REPO_ROOT, "assets", "textures", "pbr")
TEX_CACHE = os.path.join(tempfile.gettempdir(), "loc08_highlands_tex_cache")
os.makedirs(TEX_CACHE, exist_ok=True)


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0


def _ensure_scaled_jpg(src_path: str, tag: str, size: int = 512) -> str:
    """Load a repo PBR texture, resize to compact square JPEG in /tmp cache so GLBs stay <= 2.5 MB."""
    out_path = os.path.join(TEX_CACHE, f"{tag}_{size}.jpg")
    if os.path.exists(out_path) and os.path.getsize(out_path) > 100:
        return out_path
    tmp_path = f"{out_path}.{os.getpid()}.tmp.jpg"
    img = bpy.data.images.load(src_path, check_existing=False)
    img.scale(size, size)
    img.filepath_raw = tmp_path
    img.file_format = "JPEG"
    # Save via scene image settings quality
    old_fmt = bpy.context.scene.render.image_settings.file_format
    old_q = bpy.context.scene.render.image_settings.quality
    bpy.context.scene.render.image_settings.file_format = "JPEG"
    bpy.context.scene.render.image_settings.quality = 76
    img.save_render(tmp_path)
    bpy.context.scene.render.image_settings.file_format = old_fmt
    bpy.context.scene.render.image_settings.quality = old_q
    bpy.data.images.remove(img)
    os.replace(tmp_path, out_path)
    return out_path


def _save_np_image(arr: np.ndarray, name: str, is_png: bool = False) -> bpy.types.Image:
    """Save HxWx4 float32 RGBA numpy array to disk and reload as packed Blender image."""
    h, w, c = arr.shape
    ext = "png" if is_png else "jpg"
    out_path = os.path.join(TEX_CACHE, f"{name}.{ext}")
    img = bpy.data.images.new(name=f"_tmp_{name}", width=w, height=h, alpha=is_png)
    # Blender image origin is bottom-left; flip vertically from top-left numpy convention
    flipped = np.flipud(arr).astype(np.float32)
    if c == 3:
        rgba = np.ones((h, w, 4), dtype=np.float32)
        rgba[:, :, :3] = flipped
    else:
        rgba = flipped
    img.pixels.foreach_set(rgba.ravel())
    img.filepath_raw = out_path
    img.file_format = "PNG" if is_png else "JPEG"
    img.save()
    bpy.data.images.remove(img)
    loaded = bpy.data.images.load(out_path, check_existing=True)
    loaded.name = name
    return loaded


def make_repo_pbr_mat(
    name: str,
    rel_dir: str,
    uv_scale: tuple = (1.0, 1.0, 1.0),
    tint: tuple | None = None,
    tint_fac: float = 0.25,
    roughness_mult: float = 1.0,
    normal_strength: float = 0.75,
    metallic: float = 0.0,
    albedo_file: str = "albedo.jpg",
    normal_file: str = "normal.jpg",
    rough_file: str = "roughness.jpg",
    tex_size: int = 512,
    use_rough_map: bool = True,
) -> bpy.types.Material:
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nodes = nt.nodes
    links = nt.links
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Metallic"].default_value = metallic

    tdir = os.path.join(PBR_ROOT, rel_dir)
    tc = nodes.new("ShaderNodeTexCoord")
    mp = nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = uv_scale
    links.new(tc.outputs["UV"], mp.inputs["Vector"])

    tag_base = rel_dir.replace("/", "_") + "_" + albedo_file.replace(".jpg", "")
    a_src = os.path.join(tdir, albedo_file)
    if os.path.exists(a_src):
        a_jpg = _ensure_scaled_jpg(a_src, f"{tag_base}_alb", tex_size)
        img_a = bpy.data.images.load(a_jpg, check_existing=True)
        img_a.colorspace_settings.name = "sRGB"
        ta = nodes.new("ShaderNodeTexImage")
        ta.image = img_a
        links.new(mp.outputs["Vector"], ta.inputs["Vector"])
        if tint is not None:
            mix = nodes.new("ShaderNodeMix")
            mix.data_type = "RGBA"
            mix.blend_type = "MIX"
            mix.inputs["Factor"].default_value = tint_fac
            mix.inputs[7].default_value = tint
            links.new(ta.outputs["Color"], mix.inputs[6])
            links.new(mix.outputs[2], bsdf.inputs["Base Color"])
        else:
            links.new(ta.outputs["Color"], bsdf.inputs["Base Color"])

    n_src = os.path.join(tdir, normal_file)
    if os.path.exists(n_src):
        n_jpg = _ensure_scaled_jpg(n_src, f"{tag_base}_nrm", min(tex_size, 384))
        img_n = bpy.data.images.load(n_jpg, check_existing=True)
        img_n.colorspace_settings.name = "Non-Color"
        tn = nodes.new("ShaderNodeTexImage")
        tn.image = img_n
        nm = nodes.new("ShaderNodeNormalMap")
        nm.inputs["Strength"].default_value = normal_strength
        links.new(mp.outputs["Vector"], tn.inputs["Vector"])
        links.new(tn.outputs["Color"], nm.inputs["Color"])
        links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])

    r_src = os.path.join(tdir, rough_file)
    if use_rough_map and os.path.exists(r_src):
        r_jpg = _ensure_scaled_jpg(r_src, f"{tag_base}_rgh", min(tex_size, 384))
        img_r = bpy.data.images.load(r_jpg, check_existing=True)
        img_r.colorspace_settings.name = "Non-Color"
        tr = nodes.new("ShaderNodeTexImage")
        tr.image = img_r
        links.new(mp.outputs["Vector"], tr.inputs["Vector"])
        if abs(roughness_mult - 1.0) > 0.02:
            m = nodes.new("ShaderNodeMath")
            m.operation = "MULTIPLY"
            m.use_clamp = True
            m.inputs[1].default_value = roughness_mult
            links.new(tr.outputs["Color"], m.inputs[0])
            links.new(m.outputs["Value"], bsdf.inputs["Roughness"])
        else:
            links.new(tr.outputs["Color"], bsdf.inputs["Roughness"])
    else:
        bsdf.inputs["Roughness"].default_value = min(max(0.55 * roughness_mult, 0.05), 0.98)

    return mat


def make_solid_pbr_mat(
    name: str,
    color: tuple,
    roughness: float = 0.45,
    metallic: float = 0.0,
    emission: tuple | None = None,
    emission_strength: float = 0.0,
    alpha: float = 1.0,
    coat_weight: float = 0.0,
) -> bpy.types.Material:
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = color
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Alpha"].default_value = alpha
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat_weight
    if emission is not None and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = emission
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    if alpha < 0.99:
        mat.blend_method = "BLEND"
    return mat


def make_clear_glass_mat(
    name: str = "ArchitecturalClearGlass",
    tint: tuple = (0.86, 0.94, 0.96, 1.0),
    alpha: float = 0.24,
    roughness: float = 0.06,
) -> bpy.types.Material:
    """Crystal-clear architectural glass that exports cleanly to Godot Forward+."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = tint
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = 0.08
    bsdf.inputs["IOR"].default_value = 1.52
    bsdf.inputs["Alpha"].default_value = alpha
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.72
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = 0.45
    mat.blend_method = "BLEND"
    return mat


def make_solar_panel_mat(name: str = "MonocrystallineSolarPV") -> bpy.types.Material:
    """Procedural monocrystalline silicon PV solar panel with crisp silver busbars & cell grid."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    w, h = 512, 512
    img = np.zeros((h, w, 3), dtype=np.float32)
    # Deep monocrystalline photovoltaic navy-indigo silicon base
    img[:, :] = [0.035, 0.065, 0.145]
    # Subtle silicon crystal sheen variation per cell (6x10 cells)
    rng = np.random.default_rng(42)
    cols, rows = 6, 10
    cw, ch = w // cols, h // rows
    for r in range(rows):
        for c in range(cols):
            y0, y1 = r * ch, min((r + 1) * ch, h)
            x0, x1 = c * cw, min((c + 1) * cw, w)
            delta = rng.uniform(-0.012, 0.018)
            img[y0:y1, x0:x1, 0] = np.clip(0.035 + delta * 0.5, 0.01, 0.2)
            img[y0:y1, x0:x1, 1] = np.clip(0.068 + delta * 0.9, 0.02, 0.25)
            img[y0:y1, x0:x1, 2] = np.clip(0.155 + delta * 1.4, 0.06, 0.35)
            # Fine horizontal silver collector fingers
            for fy in range(y0 + 4, y1 - 2, 6):
                img[fy : fy + 1, x0 + 3 : x1 - 3] = [0.16, 0.22, 0.32]
            # Vertical busbars
            for bx in (x0 + cw // 3, x0 + (2 * cw) // 3):
                img[y0 + 2 : y1 - 2, bx : bx + 2] = [0.55, 0.60, 0.68]
            # Bright white-silver cell border gaps + diamond chamfer corners
            img[y0 : y0 + 2, x0:x1] = [0.78, 0.82, 0.86]
            img[y0:y1, x0 : x0 + 2] = [0.78, 0.82, 0.86]
    # Outer anodized aluminum border
    img[:8, :] = [0.72, 0.75, 0.78]
    img[-8:, :] = [0.72, 0.75, 0.78]
    img[:, :8] = [0.72, 0.75, 0.78]
    img[:, -8:] = [0.72, 0.75, 0.78]

    tex_img = _save_np_image(img, "loc08_solar_pv_512", is_png=False)
    tex_img.colorspace_settings.name = "sRGB"
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    ti = nt.nodes.new("ShaderNodeTexImage")
    ti.image = tex_img
    nt.links.new(ti.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Metallic"].default_value = 0.42
    bsdf.inputs["Roughness"].default_value = 0.14
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = 0.85
        bsdf.inputs["Coat Roughness"].default_value = 0.06
    return mat


def make_timber_plank_mat(
    name: str = "WarmHardwoodTimber",
    base_rgb: tuple = (0.34, 0.19, 0.10),
    roughness: float = 0.48,
    seed: int = 7,
) -> bpy.types.Material:
    """Procedural warm mukwa/cedar plank texture with wood grain & plank seams."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    w, h = 512, 512
    rng = np.random.default_rng(seed)
    y_grid, x_grid = np.mgrid[0:h, 0:w].astype(np.float32)
    img = np.zeros((h, w, 3), dtype=np.float32)
    planks = 8
    ph = h // planks
    for p in range(planks):
        y0, y1 = p * ph, min((p + 1) * ph, h)
        shade = rng.uniform(0.84, 1.16)
        freq = rng.uniform(0.06, 0.11)
        phase = rng.uniform(0, 6.28)
        grain = 0.5 + 0.5 * np.sin((y_grid[y0:y1] * freq + np.sin(x_grid[y0:y1] * 0.015 + phase) * 2.5))
        fine = rng.uniform(-0.04, 0.04, size=(y1 - y0, w))
        factor = shade * (0.86 + 0.24 * grain + fine)
        for ch in range(3):
            img[y0:y1, :, ch] = np.clip(base_rgb[ch] * factor, 0.02, 0.95)
        # Plank groove
        img[y0 : y0 + 2, :] *= 0.35
    tex_img = _save_np_image(img, f"loc08_timber_{name}", is_png=False)
    tex_img.colorspace_settings.name = "sRGB"
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    ti = nt.nodes.new("ShaderNodeTexImage")
    ti.image = tex_img
    nt.links.new(ti.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = 0.02
    return mat


# Crisp 5x7 pixel bitmap font for signage textures (no PIL required!)
_FONT_5X7 = {
    "A": ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
    "B": ["11110", "10001", "10001", "11110", "10001", "10001", "11110"],
    "C": ["01110", "10001", "10000", "10000", "10000", "10001", "01110"],
    "D": ["11110", "10001", "10001", "10001", "10001", "10001", "11110"],
    "E": ["11111", "10000", "10000", "11110", "10000", "10000", "11111"],
    "F": ["11111", "10000", "10000", "11110", "10000", "10000", "10000"],
    "G": ["01110", "10001", "10000", "10111", "10001", "10001", "01110"],
    "H": ["10001", "10001", "10001", "11111", "10001", "10001", "10001"],
    "I": ["01110", "00100", "00100", "00100", "00100", "00100", "01110"],
    "J": ["00111", "00010", "00010", "00010", "10010", "10010", "01100"],
    "K": ["10001", "10010", "10100", "11000", "10100", "10010", "10001"],
    "L": ["10000", "10000", "10000", "10000", "10000", "10000", "11111"],
    "M": ["10001", "11011", "10101", "10101", "10001", "10001", "10001"],
    "N": ["10001", "11001", "10101", "10011", "10001", "10001", "10001"],
    "O": ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
    "P": ["11110", "10001", "10001", "11110", "10000", "10000", "10000"],
    "Q": ["01110", "10001", "10001", "10001", "10101", "10010", "01101"],
    "R": ["11110", "10001", "10001", "11110", "10100", "10010", "10001"],
    "S": ["01111", "10000", "10000", "01110", "00001", "00001", "11110"],
    "T": ["11111", "00100", "00100", "00100", "00100", "00100", "00100"],
    "U": ["10001", "10001", "10001", "10001", "10001", "10001", "01110"],
    "V": ["10001", "10001", "10001", "10001", "10001", "01010", "00100"],
    "W": ["10001", "10001", "10001", "10101", "10101", "11011", "10001"],
    "X": ["10001", "10001", "01010", "00100", "01010", "10001", "10001"],
    "Y": ["10001", "10001", "01010", "00100", "00100", "00100", "00100"],
    "Z": ["11111", "00001", "00010", "00100", "01000", "10000", "11111"],
    "0": ["01110", "10011", "10101", "10101", "11001", "10001", "01110"],
    "1": ["00100", "01100", "00100", "00100", "00100", "00100", "01110"],
    "2": ["01110", "10001", "00001", "00110", "01000", "10000", "11111"],
    "3": ["11110", "00001", "00001", "01110", "00001", "00001", "11110"],
    "4": ["00010", "00110", "01010", "10010", "11111", "00010", "00010"],
    "5": ["11111", "10000", "11110", "00001", "00001", "10001", "01110"],
    "6": ["01110", "10000", "11110", "10001", "10001", "10001", "01110"],
    "7": ["11111", "00001", "00010", "00100", "01000", "01000", "01000"],
    "8": ["01110", "10001", "10001", "01110", "10001", "10001", "01110"],
    "9": ["01110", "10001", "10001", "01111", "00001", "00001", "01110"],
    "&": ["01100", "10010", "10100", "01000", "10101", "10010", "01101"],
    "-": ["00000", "00000", "00000", "11111", "00000", "00000", "00000"],
    ".": ["00000", "00000", "00000", "00000", "00000", "01100", "01100"],
    "!": ["00100", "00100", "00100", "00100", "00100", "00000", "00100"],
    "/": ["00001", "00010", "00100", "00100", "01000", "10000", "00000"],
    " ": ["00000", "00000", "00000", "00000", "00000", "00000", "00000"],
}


def make_signage_mat(
    name: str,
    lines: list[str],
    bg_rgb: tuple = (0.09, 0.10, 0.11),
    fg_rgb: tuple = (0.96, 0.92, 0.78),
    border_rgb: tuple | None = (0.85, 0.65, 0.25),
    emission_strength: float = 0.0,
    w: int = 512,
    h: int = 256,
) -> bpy.types.Material:
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    img = np.zeros((h, w, 3), dtype=np.float32)
    img[:, :] = bg_rgb
    if border_rgb is not None:
        bw = 8
        img[:bw, :] = border_rgb
        img[-bw:, :] = border_rgb
        img[:, :bw] = border_rgb
        img[:, -bw:] = border_rgb

    n_lines = max(len(lines), 1)
    line_band = (h - 32) // n_lines
    for li, raw_text in enumerate(lines):
        text = raw_text.upper()
        if not text:
            continue
        char_w_units = len(text) * 6 - 1
        scale_x = max(1, (w - 48) // max(char_w_units, 1))
        scale_y = max(1, (line_band - 12) // 7)
        scale = min(scale_x, scale_y, 7)
        total_w = char_w_units * scale
        total_h = 7 * scale
        x_start = (w - total_w) // 2
        y_start = 16 + li * line_band + (line_band - total_h) // 2
        for ci, ch in enumerate(text):
            glyph = _FONT_5X7.get(ch, _FONT_5X7[" "])
            gx0 = x_start + ci * 6 * scale
            for r in range(7):
                for c in range(5):
                    if glyph[r][c] == "1":
                        py0 = y_start + r * scale
                        px0 = gx0 + c * scale
                        img[py0 : py0 + scale, px0 : px0 + scale] = fg_rgb

    tex_img = _save_np_image(img, f"loc08_sign_{name}", is_png=False)
    tex_img.colorspace_settings.name = "sRGB"
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    ti = nt.nodes.new("ShaderNodeTexImage")
    ti.image = tex_img
    nt.links.new(ti.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.38
    if emission_strength > 0.0:
        nt.links.new(ti.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def make_leaf_card_mat(
    name: str = "MsasaLeafCard",
    leaf_rgb: tuple = (0.14, 0.30, 0.11),
    blossom_rgb: tuple | None = None,
    seed: int = 11,
) -> bpy.types.Material:
    """Alpha-cutout multi-leaf sprig PNG texture for realistic Zimbabwean Msasa & Jacaranda canopies."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    w, h = 256, 256
    rng = np.random.default_rng(seed)
    rgba = np.zeros((h, w, 4), dtype=np.float32)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    # Central dark twig stem
    stem_mask = (np.abs(xx - w * 0.5 + np.sin(yy * 0.04) * 5.0) < 3.2) & (yy > 26) & (yy < h - 10)
    rgba[stem_mask] = [0.22, 0.16, 0.10, 1.0]

    # Scatter 48 individual elliptical leaflets along twigs (zero blob/sphere look!)
    for i in range(52):
        cx = rng.uniform(34, w - 34)
        cy = rng.uniform(24, h - 28)
        ang = rng.uniform(0, math.pi)
        rx = rng.uniform(14.0, 25.0)
        ry = rng.uniform(6.0, 11.5)
        dx = xx - cx
        dy = yy - cy
        ux = dx * math.cos(ang) + dy * math.sin(ang)
        uy = -dx * math.sin(ang) + dy * math.cos(ang)
        dist2 = (ux / rx) ** 2 + (uy / ry) ** 2
        mask = dist2 <= 1.0
        if blossom_rgb is not None and rng.random() < 0.42:
            col = np.array(blossom_rgb) * rng.uniform(0.82, 1.18)
        else:
            col = np.array(leaf_rgb) * rng.uniform(0.75, 1.28)
        # Subtle midrib highlight
        vein = np.exp(-((uy / max(ry * 0.25, 1.0)) ** 2)) * 0.06
        rgba[mask, 0] = np.clip(col[0] + vein[mask], 0.01, 0.98)
        rgba[mask, 1] = np.clip(col[1] + vein[mask], 0.01, 0.98)
        rgba[mask, 2] = np.clip(col[2] + vein[mask] * 0.5, 0.01, 0.98)
        rgba[mask, 3] = 1.0

    tex_img = _save_np_image(rgba, f"loc08_leaf_{name}", is_png=True)
    tex_img.colorspace_settings.name = "sRGB"
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    ti = nt.nodes.new("ShaderNodeTexImage")
    ti.image = tex_img
    nt.links.new(ti.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(ti.outputs["Alpha"], bsdf.inputs["Alpha"])
    bsdf.inputs["Roughness"].default_value = 0.62
    mat.blend_method = "CLIP"
    mat.use_backface_culling = False
    return mat


# ---------------------------------------------------------------------------
# Geometry Primitives with Automatic Box UVs & O(1) Bevel Trim
# ---------------------------------------------------------------------------

def _apply_box_uvs(bm: bmesh.types.BMesh, uv_scale: float = 0.5) -> None:
    uv_layer = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in f.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                u, v = co.x * uv_scale, co.y * uv_scale
            elif ax >= ay and ax >= az:
                u, v = co.y * uv_scale, co.z * uv_scale
            else:
                u, v = co.x * uv_scale, co.z * uv_scale
            loop[uv_layer].uv = (u, v)


def _apply_planar_face_uvs(bm: bmesh.types.BMesh, sx: float, sy: float, sz: float) -> None:
    """Fit 0..1 UVs cleanly onto each face of a centered box (ideal for signs & solar panels)."""
    uv_layer = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in f.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                u = (co.x / max(sx, 1e-4)) + 0.5
                v = (co.y / max(sy, 1e-4)) + 0.5
            elif ay >= ax and ay >= az:
                u = (co.x / max(sx, 1e-4)) + 0.5
                v = (co.z / max(sz, 1e-4)) + 0.5
            else:
                u = (co.y / max(sy, 1e-4)) + 0.5
                v = (co.z / max(sz, 1e-4)) + 0.5
            loop[uv_layer].uv = (u, v)


def add_box(
    name: str,
    loc: tuple,
    size: tuple,
    mat: bpy.types.Material,
    rot: tuple = (0.0, 0.0, 0.0),
    bevel: float = 0.0,
    uv_scale: float = 0.5,
    fit_uv: bool = False,
    parent: bpy.types.Object | None = None,
) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    if bevel > 0.0:
        bmesh.ops.bevel(
            bm,
            geom=list(bm.edges),
            offset=min(bevel, min(size) * 0.35),
            segments=1,
            affect="EDGES",
            clamp_overlap=True,
        )
    if fit_uv:
        _apply_planar_face_uvs(bm, size[0], size[1], size[2])
    else:
        _apply_box_uvs(bm, uv_scale)
    bm.to_mesh(mesh)
    bm.free()
    obj.location = loc
    obj.rotation_euler = rot
    obj.data.materials.append(mat)
    if parent is not None:
        obj.parent = parent
    return obj


def add_cylinder(
    name: str,
    loc: tuple,
    radius: float,
    depth: float,
    mat: bpy.types.Material,
    rot: tuple = (0.0, 0.0, 0.0),
    segments: int = 12,
    radius2: float | None = None,
    uv_scale: float = 0.5,
    parent: bpy.types.Object | None = None,
) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    bm = bmesh.new()
    r2 = radius if radius2 is None else radius2
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segments,
        radius1=radius,
        radius2=r2,
        depth=depth,
    )
    _apply_box_uvs(bm, uv_scale)
    bm.to_mesh(mesh)
    bm.free()
    obj.location = loc
    obj.rotation_euler = rot
    obj.data.materials.append(mat)
    for p in obj.data.polygons:
        p.use_smooth = True
    if parent is not None:
        obj.parent = parent
    return obj


def add_tube_between(
    name: str,
    p0: tuple,
    p1: tuple,
    radius: float,
    mat: bpy.types.Material,
    segments: int = 8,
    parent: bpy.types.Object | None = None,
) -> bpy.types.Object:
    v0 = Vector(p0)
    v1 = Vector(p1)
    diff = v1 - v0
    length = diff.length
    if length < 1e-4:
        return add_box(name, p0, (radius, radius, radius), mat, parent=parent)
    mid = (v0 + v1) * 0.5
    quat = Vector((0.0, 0.0, 1.0)).rotation_difference(diff.normalized())
    return add_cylinder(
        name=name,
        loc=(mid.x, mid.y, mid.z),
        radius=radius,
        depth=length,
        mat=mat,
        rot=tuple(quat.to_euler()),
        segments=segments,
        parent=parent,
    )


def add_leaf_card_tree(
    name: str,
    base_loc: tuple,
    bark_mat: bpy.types.Material,
    leaf_mat: bpy.types.Material,
    height: float = 6.2,
    canopy_radius: float = 2.8,
    seed: int = 101,
    parent: bpy.types.Object | None = None,
) -> bpy.types.Object:
    """Sculpted multi-branch trunk + crossed alpha leaf-card canopy clusters (ZERO spheres/cones!)."""
    rng = random.Random(seed)
    root = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(root)
    root.location = base_loc
    if parent is not None:
        root.parent = parent

    # Multi-segment tapered trunk + 5 spreading primary limbs
    trunk_h = height * 0.44
    add_cylinder(
        f"{name}_TrunkLower",
        (0.0, 0.0, trunk_h * 0.5),
        radius=0.26 * (height / 6.0),
        radius2=0.17 * (height / 6.0),
        depth=trunk_h,
        mat=bark_mat,
        segments=8,
        parent=root,
    )

    branch_tips: list[Vector] = []
    n_branches = 5
    for bi in range(n_branches):
        az = (bi / n_branches) * math.tau + rng.uniform(-0.28, 0.28)
        elev = rng.uniform(0.45, 0.85)
        blen = canopy_radius * rng.uniform(0.75, 1.08)
        p0 = Vector((0.0, 0.0, trunk_h * 0.90))
        p1 = p0 + Vector((math.cos(az) * blen, math.sin(az) * blen, blen * elev))
        add_tube_between(f"{name}_Branch_{bi}", tuple(p0), tuple(p1), 0.10, bark_mat, segments=6, parent=root)
        branch_tips.append(p1)
        # Sub-branch
        az2 = az + rng.uniform(-0.65, 0.65)
        p2 = p1 + Vector((math.cos(az2) * blen * 0.55, math.sin(az2) * blen * 0.55, blen * 0.35))
        add_tube_between(f"{name}_SubBranch_{bi}", tuple(p1), tuple(p2), 0.06, bark_mat, segments=5, parent=root)
        branch_tips.append(p2)

    # Crown apex tip
    branch_tips.append(Vector((0.0, 0.0, height * 0.88)))

    # Build a single merged bmesh of crossed alpha leaf cards around all branch tips
    mesh = bpy.data.meshes.new(f"{name}_CanopyCards")
    canopy_obj = bpy.data.objects.new(f"{name}_CanopyCards", mesh)
    bpy.context.collection.objects.link(canopy_obj)
    canopy_obj.parent = root
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.verify()

    def _add_card(center: Vector, card_w: float, card_h: float, rot_eul: Euler) -> None:
        hw, hh = card_w * 0.5, card_h * 0.5
        rot_m = rot_eul.to_matrix()
        corners = [
            Vector((-hw, 0.0, -hh)),
            Vector((hw, 0.0, -hh)),
            Vector((hw, 0.0, hh)),
            Vector((-hw, 0.0, hh)),
        ]
        verts = [bm.verts.new(center + rot_m @ c) for c in corners]
        face = bm.faces.new(verts)
        uvs = [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]
        for loop, uv in zip(face.loops, uvs):
            loop[uv_layer].uv = uv

    for tip in branch_tips:
        for k in range(4):
            jitter = Vector((rng.uniform(-0.55, 0.55), rng.uniform(-0.55, 0.55), rng.uniform(-0.32, 0.42)))
            cw = rng.uniform(1.15, 1.75) * (canopy_radius / 2.6)
            ch = rng.uniform(1.05, 1.55) * (canopy_radius / 2.6)
            e1 = Euler((rng.uniform(-0.45, 0.45), rng.uniform(-0.35, 0.35), rng.uniform(0, math.tau)))
            e2 = Euler((e1.x + rng.uniform(-0.3, 0.3), e1.y + 0.55, e1.z + math.pi * 0.5))
            _add_card(tip + jitter, cw, ch, e1)
            _add_card(tip + jitter, cw * 0.92, ch * 0.92, e2)

    bm.to_mesh(mesh)
    bm.free()
    canopy_obj.data.materials.append(leaf_mat)
    return root


def add_catenary_cable_with_bulbs(
    name: str,
    p0: tuple,
    p1: tuple,
    sag: float,
    cable_mat: bpy.types.Material,
    bulb_mat: bpy.types.Material,
    socket_mat: bpy.types.Material,
    n_segments: int = 12,
    n_bulbs: int = 9,
    parent: bpy.types.Object | None = None,
) -> bpy.types.Object:
    """Merged catenary festoon cable + hanging warm glowing Edison bulbs."""
    root = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(root)
    if parent is not None:
        root.parent = parent

    v0 = Vector(p0)
    v1 = Vector(p1)

    def _pt(t: float) -> Vector:
        p = v0.lerp(v1, t)
        p.z -= 4.0 * sag * t * (1.0 - t)
        return p

    # Cable segments
    pts = [_pt(i / n_segments) for i in range(n_segments + 1)]
    for i in range(n_segments):
        add_tube_between(f"{name}_Seg{i}", tuple(pts[i]), tuple(pts[i + 1]), 0.014, cable_mat, segments=5, parent=root)

    # Bulbs along cable
    mesh_b = bpy.data.meshes.new(f"{name}_Bulbs")
    obj_b = bpy.data.objects.new(f"{name}_Bulbs", mesh_b)
    bpy.context.collection.objects.link(obj_b)
    obj_b.parent = root
    bm_b = bmesh.new()

    mesh_s = bpy.data.meshes.new(f"{name}_Sockets")
    obj_s = bpy.data.objects.new(f"{name}_Sockets", mesh_s)
    bpy.context.collection.objects.link(obj_s)
    obj_s.parent = root
    bm_s = bmesh.new()

    for bi in range(1, n_bulbs + 1):
        t = bi / (n_bulbs + 1)
        bp = _pt(t)
        # Drop socket
        mat_s = Matrix.Translation((bp.x, bp.y, bp.z - 0.055))
        bmesh.ops.create_cone(bm_s, cap_ends=True, segments=6, radius1=0.018, radius2=0.014, depth=0.09, matrix=mat_s)
        # Glowing Edison bulb
        mat_b = Matrix.Translation((bp.x, bp.y, bp.z - 0.135))
        bmesh.ops.create_icosphere(bm_b, subdivisions=1, radius=0.052, matrix=mat_b)

    _apply_box_uvs(bm_s, 1.0)
    _apply_box_uvs(bm_b, 1.0)
    bm_s.to_mesh(mesh_s)
    bm_b.to_mesh(mesh_b)
    bm_s.free()
    bm_b.free()
    obj_s.data.materials.append(socket_mat)
    obj_b.data.materials.append(bulb_mat)
    for p in obj_b.data.polygons:
        p.use_smooth = True
    return root


def export_glb(out_path: str) -> dict:
    """Export current scene (meshes only, no cameras/lights) as compact GLB and report size + tri count."""
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    # Remove any preview cameras/lights before export
    for obj in list(bpy.data.objects):
        if obj.type in {"CAMERA", "LIGHT"}:
            bpy.data.objects.remove(obj, do_unlink=True)

    tris = 0
    meshes = 0
    for obj in bpy.data.objects:
        if obj.type == "MESH" and obj.data is not None:
            meshes += 1
            obj.data.calc_loop_triangles()
            tris += len(obj.data.loop_triangles)

    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_jpeg_quality=76,
        export_yup=True,
        export_apply=True,
        export_lights=False,
        export_cameras=False,
    )
    size_bytes = os.path.getsize(out_path)
    size_mb = size_bytes / (1024.0 * 1024.0)
    print(f"[EXPORT] {out_path} -> {size_mb:.3f} MB ({size_bytes} bytes), {meshes} meshes, {tris} tris")
    if size_bytes > int(2.5 * 1024 * 1024):
        raise RuntimeError(f"GLB exceeds 2.5 MB limit: {size_mb:.3f} MB ({out_path})")
    return {"path": out_path, "bytes": size_bytes, "mb": round(size_mb, 3), "meshes": meshes, "tris": tris}


def render_cycles_agx_preview(
    out_png: str,
    cam_loc: tuple,
    target_loc: tuple,
    lens: float = 34.0,
    night_mode: bool = False,
    samples: int = 24,
    extra_lights: list[dict] | None = None,
) -> None:
    """Render 960x540 Cycles AgX denoised preview PNG for visual inspection."""
    os.makedirs(os.path.dirname(out_png), exist_ok=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 6
    scene.cycles.diffuse_bounces = 3
    scene.cycles.glossy_bounces = 3
    scene.render.resolution_x = 960
    scene.render.resolution_y = 540
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"

    scene.view_settings.view_transform = "AgX"
    try:
        scene.view_settings.look = "AgX - Medium High Contrast"
    except Exception:
        pass
    scene.view_settings.exposure = 0.25 if night_mode else -1.85

    # World sky
    world = bpy.data.worlds.new("PreviewWorld")
    scene.world = world
    world.use_nodes = True
    nt = world.node_tree
    bg = nt.nodes.get("Background")
    if night_mode:
        # Warm twilight Harare evening sky
        bg.inputs["Color"].default_value = (0.025, 0.035, 0.075, 1.0)
        bg.inputs["Strength"].default_value = 0.55
    else:
        sky = nt.nodes.new("ShaderNodeTexSky")
        sky.sky_type = "NISHITA"
        sky.sun_elevation = math.radians(26.0)
        sky.sun_rotation = math.radians(122.0)
        sky.altitude = 1490.0  # Harare Highveld altitude (1,490 m!)
        nt.links.new(sky.outputs["Color"], bg.inputs["Color"])
        bg.inputs["Strength"].default_value = 0.55

    if extra_lights:
        for idx, cfg in enumerate(extra_lights):
            ld = bpy.data.lights.new(f"PrevLight_{idx}", type=cfg.get("type", "POINT"))
            ld.energy = cfg.get("energy", 350.0)
            ld.color = cfg.get("color", (1.0, 0.78, 0.45))
            if hasattr(ld, "shadow_soft_size"):
                ld.shadow_soft_size = cfg.get("radius", 0.35)
            lo = bpy.data.objects.new(f"PrevLight_{idx}", ld)
            bpy.context.collection.objects.link(lo)
            lo.location = cfg["loc"]

    cam_d = bpy.data.cameras.new("PreviewCam")
    cam_d.lens = lens
    cam_d.clip_end = 500.0
    cam_o = bpy.data.objects.new("PreviewCam", cam_d)
    bpy.context.collection.objects.link(cam_o)
    cam_o.location = cam_loc
    direction = Vector(target_loc) - Vector(cam_loc)
    cam_o.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam_o

    scene.render.filepath = out_png
    bpy.ops.render.render(write_still=True)
    print(f"[PREVIEW] Rendered {out_png}")
