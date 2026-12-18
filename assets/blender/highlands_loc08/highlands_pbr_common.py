"""Shared Blender 4.3 photorealistic PBR, graded repo textures, procedural bark/timber,
3D TTF extruded signage, gnarled leaf-card foliage, and 1280x720 Cycles AgX helpers for LOC-08 Highlands.
"""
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
PBR_FP07_ROOT = os.path.join(REPO_ROOT, "assets", "textures", "pbr_fp07")
TEX_CACHE = os.path.join(tempfile.gettempdir(), "loc08_highlands_tex_cache_fp07_v4")
os.makedirs(TEX_CACHE, exist_ok=True)

FONT_SERIF_BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf"
FONT_SANS_BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"

MAX_GLB_BYTES = int(2.38 * 1024 * 1024)  # Strict <= 2.38 MB budget for FP-07 GitHub upload


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0


def _save_np_image(
    arr: np.ndarray,
    name: str,
    is_png: bool = False,
    jpeg_quality: int = 74,
    non_color: bool = False,
) -> bpy.types.Image:
    """Save HxWx(3|4) float32 sRGB/linear numpy array (top-left origin) to TEX_CACHE and load as Blender Image."""
    h, w, c = arr.shape
    ext = "png" if is_png else "jpg"
    out_path = os.path.join(TEX_CACHE, f"{name}.{ext}")
    if not (os.path.exists(out_path) and os.path.getsize(out_path) > 128):
        tmp_path = f"{out_path}.{os.getpid()}.tmp.{ext}"
        img = bpy.data.images.new(name=f"_tmp_{name}", width=w, height=h, alpha=is_png)
        img.colorspace_settings.name = "Non-Color" if non_color else "sRGB"
        flipped = np.flipud(np.clip(arr, 0.0, 1.0)).astype(np.float32)
        if c == 3:
            rgba = np.ones((h, w, 4), dtype=np.float32)
            rgba[:, :, :3] = flipped
        else:
            rgba = flipped
        img.pixels.foreach_set(rgba.ravel())
        img.filepath_raw = tmp_path
        img.file_format = "PNG" if is_png else "JPEG"
        old_fmt = bpy.context.scene.render.image_settings.file_format
        old_q = bpy.context.scene.render.image_settings.quality
        old_cm = bpy.context.scene.view_settings.view_transform
        old_exp = bpy.context.scene.view_settings.exposure
        if is_png:
            img.save()
        else:
            # Use Standard / 0 exposure so save_render writes exact sRGB/Non-Color bytes without AgX distortion!
            bpy.context.scene.view_settings.view_transform = "Standard"
            bpy.context.scene.view_settings.exposure = 0.0
            bpy.context.scene.render.image_settings.file_format = "JPEG"
            bpy.context.scene.render.image_settings.quality = jpeg_quality
            if non_color:
                img.save()
            else:
                img.save_render(tmp_path)
        bpy.context.scene.render.image_settings.file_format = old_fmt
        bpy.context.scene.render.image_settings.quality = old_q
        bpy.context.scene.view_settings.view_transform = old_cm
        bpy.context.scene.view_settings.exposure = old_exp
        bpy.data.images.remove(img)
        os.replace(tmp_path, out_path)

    loaded = bpy.data.images.load(out_path, check_existing=True)
    loaded.colorspace_settings.name = "Non-Color" if non_color else "sRGB"
    return loaded


def _load_repo_as_np(src_path: str, size: int) -> np.ndarray:
    """Load a repo texture into an HxWx3 float32 array in [0, 1] (top-left origin)."""
    img = bpy.data.images.load(src_path, check_existing=False)
    if img.size[0] != size or img.size[1] != size:
        img.scale(size, size)
    px = np.empty(size * size * 4, dtype=np.float32)
    img.pixels.foreach_get(px)
    bpy.data.images.remove(img)
    arr = px.reshape((size, size, 4))[:, :, :3]
    return np.flipud(arr).copy()


def _ensure_graded_repo_jpg(
    src_path: str,
    tag: str,
    size: int = 512,
    grade_rgb: tuple = (1.0, 1.0, 1.0),
    lift_rgb: tuple = (0.0, 0.0, 0.0),
    gamma: float = 1.0,
    contrast: float = 1.0,
    ashlar_courses: int = 0,
    weather_streaks: float = 0.0,
    non_color: bool = False,
    jpeg_quality: int = 74,
) -> bpy.types.Image:
    """Load, resize, and color-grade a repo PBR texture directly in pixel space so glTF & Cycles match 100%."""
    size = min(size, 384)
    out_path = os.path.join(TEX_CACHE, f"{tag}_{size}.jpg")
    if os.path.exists(out_path) and os.path.getsize(out_path) > 128:
        loaded = bpy.data.images.load(out_path, check_existing=True)
        loaded.colorspace_settings.name = "Non-Color" if non_color else "sRGB"
        return loaded

    arr = _load_repo_as_np(src_path, size)
    if not non_color:
        if abs(gamma - 1.0) > 1e-3:
            arr = np.power(np.clip(arr, 1e-5, 1.0), gamma)
        if abs(contrast - 1.0) > 1e-3:
            mean = arr.mean(axis=(0, 1), keepdims=True)
            arr = (arr - mean) * contrast + mean
        for ch in range(3):
            arr[:, :, ch] = arr[:, :, ch] * grade_rgb[ch] + lift_rgb[ch]

        # Optional horizontal dressed travertine stone ashlar courses (authentic Harare architectural stone cladding!)
        if ashlar_courses > 0:
            rng = np.random.default_rng(abs(hash(tag)) % (2**31))
            ch_h = size // ashlar_courses
            for r in range(ashlar_courses):
                y0 = r * ch_h
                y1 = min((r + 1) * ch_h, size)
                n_blocks = 3 if (r % 2 == 0) else 4
                bw = size // n_blocks
                offset = (bw // 2) if (r % 2 == 1) else 0
                for b in range(n_blocks + 1):
                    x0 = max(0, b * bw - offset)
                    x1 = min(size, (b + 1) * bw - offset)
                    if x1 <= x0:
                        continue
                    tone = rng.uniform(0.90, 1.09)
                    warmth = rng.uniform(-0.025, 0.025)
                    arr[y0:y1, x0:x1, 0] *= tone + warmth
                    arr[y0:y1, x0:x1, 1] *= tone + warmth * 0.4
                    arr[y0:y1, x0:x1, 2] *= tone - warmth * 0.5
                    # Crisp vertical stone joint groove
                    if x0 > 0:
                        arr[y0:y1, max(0, x0 - 1) : min(size, x0 + 2)] *= 0.58
                # Crisp horizontal mortar/shadow bed joint
                arr[y0 : min(size, y0 + 3), :] *= 0.52
                if y0 + 3 < size:
                    arr[y0 + 3 : min(size, y0 + 5), :] *= 1.07  # slight top highlight bevel

        # Optional subtle rain-weathering streaks from coping / parapet edge
        if weather_streaks > 0.0:
            rng = np.random.default_rng((abs(hash(tag)) + 77) % (2**31))
            yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
            # Subtle vertical drip columns concentrated near top edge
            col_noise = np.zeros(size, dtype=np.float32)
            for freq, amp in [(7, 0.4), (19, 0.35), (43, 0.25)]:
                ph = rng.uniform(0, math.tau)
                col_noise += amp * (0.5 + 0.5 * np.sin(np.linspace(0, freq * math.tau, size) + ph))
            col_noise = np.clip((col_noise - 0.55) * 2.2, 0.0, 1.0)
            top_fade = np.exp(-yy / (size * 0.38))
            bot_splash = np.exp(-(size - 1 - yy) / (size * 0.14)) * 0.55
            stain = (top_fade * col_noise[None, :] + bot_splash * 0.45) * weather_streaks
            arr[:, :, 0] *= 1.0 - stain * 0.58
            arr[:, :, 1] *= 1.0 - stain * 0.62
            arr[:, :, 2] *= 1.0 - stain * 0.66
    else:
        # Non-color roughness scaling or ashlar normal relief
        if ashlar_courses > 0 and "nrm" in tag:
            ch_h = size // ashlar_courses
            for r in range(ashlar_courses):
                y0 = r * ch_h
                # Tilt normal along horizontal groove
                arr[y0 : min(size, y0 + 2), :, 1] = 0.22
                arr[min(size - 1, y0 + 2) : min(size, y0 + 4), :, 1] = 0.78
                n_blocks = 3 if (r % 2 == 0) else 4
                bw = size // n_blocks
                offset = (bw // 2) if (r % 2 == 1) else 0
                y1 = min((r + 1) * ch_h, size)
                for b in range(1, n_blocks + 1):
                    x0 = b * bw - offset
                    if 2 <= x0 < size - 2:
                        arr[y0:y1, x0 - 1 : x0 + 1, 0] = 0.25
                        arr[y0:y1, x0 + 1 : x0 + 2, 0] = 0.75
        elif abs(grade_rgb[0] - 1.0) > 1e-3:
            arr = np.clip(arr * grade_rgb[0], 0.06, 0.98)

    return _save_np_image(arr, f"{tag}_{size}", is_png=False, jpeg_quality=jpeg_quality, non_color=non_color)


def _height_to_normal(height: np.ndarray, strength: float = 2.5) -> np.ndarray:
    """Convert 2D float32 heightmap [0..1] to tangent-space RGB normal map [0..1]."""
    dx = np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)
    dy = np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)
    nx = -dx * strength
    ny = dy * strength
    nz = np.ones_like(height)
    inv_len = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    nrm = np.stack([nx * inv_len * 0.5 + 0.5, ny * inv_len * 0.5 + 0.5, nz * inv_len * 0.5 + 0.5], axis=-1)
    return np.clip(nrm, 0.0, 1.0).astype(np.float32)


def make_repo_pbr_mat(
    name: str,
    rel_dir: str,
    uv_scale: tuple = (1.0, 1.0, 1.0),
    grade_rgb: tuple = (1.0, 1.0, 1.0),
    lift_rgb: tuple = (0.0, 0.0, 0.0),
    gamma: float = 1.0,
    contrast: float = 1.0,
    ashlar_courses: int = 0,
    weather_streaks: float = 0.0,
    roughness_mult: float = 1.0,
    normal_strength: float = 0.85,
    metallic: float = 0.0,
    albedo_file: str = "albedo.jpg",
    normal_file: str = "normal.jpg",
    rough_file: str = "roughness.jpg",
    tex_size: int = 512,
    nrm_size: int = 256,
    use_rough_map: bool = True,
) -> bpy.types.Material:
    """Create a glTF-faithful PBR material backed by real Harare repo PBR textures with crisp pixel-level grading."""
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

    # Unique tag for graded variant so different materials sharing a source dir get exact graded JPEGs
    has_grade = (
        grade_rgb != (1.0, 1.0, 1.0)
        or lift_rgb != (0.0, 0.0, 0.0)
        or abs(gamma - 1.0) > 1e-3
        or abs(contrast - 1.0) > 1e-3
        or ashlar_courses > 0
        or weather_streaks > 0.0
    )
    src_tag = rel_dir.replace("/", "_") + "_" + albedo_file.replace(".jpg", "")
    alb_tag = f"{name}_alb" if has_grade else f"{src_tag}_alb"

    a_src = os.path.join(tdir, albedo_file)
    if os.path.exists(a_src):
        img_a = _ensure_graded_repo_jpg(
            a_src,
            alb_tag,
            size=tex_size,
            grade_rgb=grade_rgb,
            lift_rgb=lift_rgb,
            gamma=gamma,
            contrast=contrast,
            ashlar_courses=ashlar_courses,
            weather_streaks=weather_streaks,
            non_color=False,
        )
        ta = nodes.new("ShaderNodeTexImage")
        ta.image = img_a
        links.new(mp.outputs["Vector"], ta.inputs["Vector"])
        links.new(ta.outputs["Color"], bsdf.inputs["Base Color"])

    n_src = os.path.join(tdir, normal_file)
    if os.path.exists(n_src):
        nrm_tag = f"{name}_nrm" if ashlar_courses > 0 else f"{src_tag}_nrm"
        img_n = _ensure_graded_repo_jpg(
            n_src,
            nrm_tag,
            size=nrm_size,
            ashlar_courses=ashlar_courses,
            non_color=True,
            jpeg_quality=72,
        )
        tn = nodes.new("ShaderNodeTexImage")
        tn.image = img_n
        nm = nodes.new("ShaderNodeNormalMap")
        nm.inputs["Strength"].default_value = normal_strength
        links.new(mp.outputs["Vector"], tn.inputs["Vector"])
        links.new(tn.outputs["Color"], nm.inputs["Color"])
        links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])

    r_src = os.path.join(tdir, rough_file)
    if use_rough_map and os.path.exists(r_src):
        r_tag = f"{src_tag}_rgh_{int(round(roughness_mult * 100))}"
        img_r = _ensure_graded_repo_jpg(
            r_src,
            r_tag,
            size=min(nrm_size, 128),
            grade_rgb=(roughness_mult, roughness_mult, roughness_mult),
            non_color=True,
            jpeg_quality=68,
        )
        tr = nodes.new("ShaderNodeTexImage")
        tr.image = img_r
        links.new(mp.outputs["Vector"], tr.inputs["Vector"])
        links.new(tr.outputs["Color"], bsdf.inputs["Roughness"])
    else:
        bsdf.inputs["Roughness"].default_value = min(max(0.68 * roughness_mult, 0.08), 0.96)

    return mat


def _ensure_polyhaven_jpg(
    src_path: str,
    tag: str,
    size: int = 384,
    grade_rgb: tuple = (1.0, 1.0, 1.0),
    lift_rgb: tuple = (0.0, 0.0, 0.0),
    gamma: float = 1.0,
    contrast: float = 1.0,
    weather_streaks: float = 0.0,
    moss_tint: float = 0.0,
    rough_bias: float = 0.0,
    non_color: bool = False,
    jpeg_quality: int = 72,
) -> bpy.types.Image:
    """Downsample & optionally color-grade a real CC0 PolyHaven scanned PBR map for compact <=2.38 MB GLBs."""
    size = min(size, 384)
    out_path = os.path.join(TEX_CACHE, f"ph_{tag}_{size}.jpg")
    if os.path.exists(out_path) and os.path.getsize(out_path) > 128:
        loaded = bpy.data.images.load(out_path, check_existing=True)
        loaded.colorspace_settings.name = "Non-Color" if non_color else "sRGB"
        return loaded

    arr = _load_repo_as_np(src_path, size)
    if not non_color:
        if abs(gamma - 1.0) > 1e-3:
            arr = np.power(np.clip(arr, 1e-5, 1.0), gamma)
        if abs(contrast - 1.0) > 1e-3:
            mean = arr.mean(axis=(0, 1), keepdims=True)
            arr = (arr - mean) * contrast + mean
        for ch in range(3):
            arr[:, :, ch] = arr[:, :, ch] * grade_rgb[ch] + lift_rgb[ch]

        if weather_streaks > 0.0:
            rng = np.random.default_rng((abs(hash(tag)) + 131) % (2**31))
            yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
            col_noise = np.zeros(size, dtype=np.float32)
            for freq, amp in [(6, 0.40), (17, 0.35), (39, 0.25)]:
                ph = rng.uniform(0, math.tau)
                col_noise += amp * (0.5 + 0.5 * np.sin(np.linspace(0, freq * math.tau, size) + ph))
            col_noise = np.clip((col_noise - 0.52) * 2.2, 0.0, 1.0)
            top_fade = np.exp(-yy / (size * 0.36))
            bot_splash = np.exp(-(size - 1 - yy) / (size * 0.16)) * 0.65
            stain = (top_fade * col_noise[None, :] + bot_splash * 0.50) * weather_streaks
            arr[:, :, 0] *= 1.0 - stain * 0.55
            arr[:, :, 1] *= 1.0 - stain * 0.58
            arr[:, :, 2] *= 1.0 - stain * 0.62

        if moss_tint > 0.0:
            # Subtle mossy/water-line patina for carved Harare garden stone & fountain limestone
            yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
            m_pat = (
                0.5
                + 0.28 * np.sin(xx * 0.055 + np.cos(yy * 0.045) * 2.2)
                + 0.22 * np.cos(yy * 0.075 - xx * 0.03)
            )
            bot_band = np.exp(-(size - 1 - yy) / (size * 0.34))
            moss_mask = np.clip((m_pat * 0.55 + bot_band * 0.75 - 0.35) * moss_tint * 1.4, 0.0, 0.65)
            moss_col = np.array([0.16, 0.22, 0.12], dtype=np.float32)
            arr = arr * (1.0 - moss_mask[:, :, None]) + moss_col[None, None, :] * moss_mask[:, :, None]

        arr = np.clip(arr, 0.01, 0.98)
    else:
        if abs(grade_rgb[0] - 1.0) > 1e-3 or abs(rough_bias) > 1e-3:
            arr = np.clip(arr * grade_rgb[0] + rough_bias, 0.05, 0.98)

    return _save_np_image(arr, f"ph_{tag}_{size}", is_png=False, jpeg_quality=jpeg_quality, non_color=non_color)


def make_polyhaven_pbr_mat(
    name: str,
    pack: str,
    uv_scale: tuple = (1.0, 1.0, 1.0),
    grade_rgb: tuple = (1.0, 1.0, 1.0),
    lift_rgb: tuple = (0.0, 0.0, 0.0),
    gamma: float = 1.0,
    contrast: float = 1.0,
    weather_streaks: float = 0.0,
    moss_tint: float = 0.0,
    roughness_mult: float = 1.0,
    roughness_bias: float = 0.0,
    normal_strength: float = 1.0,
    metallic: float = 0.0,
    coat_weight: float = 0.0,
    fallback_color: tuple | None = None,
    tex_size: int = 384,
    nrm_size: int = 256,
    rgh_size: int = 128,
    use_rough_map: bool = True,
    double_sided: bool = False,
) -> bpy.types.Material:
    """Real CC0 PolyHaven scanned photogrammetry PBR (384px albedo / 256px normal / 128px roughness)."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nodes = nt.nodes
    links = nt.links
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Metallic"].default_value = metallic
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat_weight
    if double_sided:
        mat.use_backface_culling = False

    tdir = os.path.join(PBR_FP07_ROOT, pack)
    tc = nodes.new("ShaderNodeTexCoord")
    mp = nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = uv_scale
    links.new(tc.outputs["UV"], mp.inputs["Vector"])

    has_grade = (
        grade_rgb != (1.0, 1.0, 1.0)
        or lift_rgb != (0.0, 0.0, 0.0)
        or abs(gamma - 1.0) > 1e-3
        or abs(contrast - 1.0) > 1e-3
        or weather_streaks > 0.0
        or moss_tint > 0.0
    )
    alb_src = os.path.join(tdir, "albedo.jpg")
    if os.path.exists(alb_src) and fallback_color is None:
        alb_tag = f"{name}_alb" if has_grade else f"{pack}_alb"
        img_a = _ensure_polyhaven_jpg(
            alb_src, alb_tag, size=min(tex_size, 384),
            grade_rgb=grade_rgb, lift_rgb=lift_rgb, gamma=gamma, contrast=contrast,
            weather_streaks=weather_streaks, moss_tint=moss_tint, non_color=False, jpeg_quality=72,
        )
        ta = nodes.new("ShaderNodeTexImage")
        ta.image = img_a
        links.new(mp.outputs["Vector"], ta.inputs["Vector"])
        links.new(ta.outputs["Color"], bsdf.inputs["Base Color"])
    elif fallback_color is not None:
        bsdf.inputs["Base Color"].default_value = fallback_color

    nrm_src = os.path.join(tdir, "normal.jpg")
    if os.path.exists(nrm_src):
        img_n = _ensure_polyhaven_jpg(
            nrm_src, f"{pack}_nrm", size=min(nrm_size, 256), non_color=True, jpeg_quality=70,
        )
        tn = nodes.new("ShaderNodeTexImage")
        tn.image = img_n
        nm = nodes.new("ShaderNodeNormalMap")
        nm.inputs["Strength"].default_value = normal_strength
        links.new(mp.outputs["Vector"], tn.inputs["Vector"])
        links.new(tn.outputs["Color"], nm.inputs["Color"])
        links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])

    rgh_src = os.path.join(tdir, "roughness.jpg")
    if use_rough_map and os.path.exists(rgh_src):
        r_tag = f"{pack}_rgh_{int(round(roughness_mult * 100))}_{int(round(roughness_bias * 100))}"
        img_r = _ensure_polyhaven_jpg(
            rgh_src, r_tag, size=min(rgh_size, 128),
            grade_rgb=(roughness_mult, roughness_mult, roughness_mult),
            rough_bias=roughness_bias, non_color=True, jpeg_quality=65,
        )
        tr = nodes.new("ShaderNodeTexImage")
        tr.image = img_r
        links.new(mp.outputs["Vector"], tr.inputs["Vector"])
        links.new(tr.outputs["Color"], bsdf.inputs["Roughness"])
    else:
        bsdf.inputs["Roughness"].default_value = min(max(0.68 * roughness_mult + roughness_bias, 0.08), 0.96)

    return mat


def make_boxwood_leaf_card_mat(
    name: str = "BoxwoodFineLeafCard",
    dark_rgb: tuple = (0.045, 0.16, 0.032),
    bright_rgb: tuple = (0.24, 0.44, 0.075),
    floral_rgb: tuple | None = (0.96, 0.93, 0.78),
    seed: int = 164,
) -> bpy.types.Material:
    """Alpha-cutout dense fine boxwood sprig with tiny individual oval leaves + optional jasmine flower flecks."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    w = h = 256
    rng = np.random.default_rng(seed)
    rgba = np.zeros((h, w, 4), dtype=np.float32)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)

    # Fine dark woody twigs in center
    for ang_t in (-0.35, 0.0, 0.35):
        cx0, cy0 = w * 0.5, h * 0.85
        dx = xx - cx0
        dy = cy0 - yy
        s = (dx * math.sin(ang_t) + dy * math.cos(ang_t)) / (h * 0.72)
        t = dx * math.cos(ang_t) - dy * math.sin(ang_t)
        sm = (s >= 0.0) & (s <= 1.0) & (np.abs(t) < 2.4)
        rgba[sm] = [0.14, 0.11, 0.07, 1.0]

    # 160 tightly clustered small oval boxwood leaves creating an authentic ragged organic silhouette
    for _ in range(165):
        ang_p = rng.uniform(0, math.tau)
        rad_p = (rng.random() ** 0.55) * (w * 0.44)
        cx = w * 0.5 + math.cos(ang_p) * rad_p
        cy = h * 0.50 + math.sin(ang_p) * rad_p * 0.92
        rx = rng.uniform(9.5, 16.5)
        ry = rng.uniform(5.2, 9.2)
        ang = rng.uniform(0, math.pi)
        ca, sa = math.cos(ang), math.sin(ang)
        dx = xx - cx
        dy = yy - cy
        ux = dx * ca + dy * sa
        uy = -dx * sa + dy * ca
        d2 = (ux / rx) ** 2 + (uy / ry) ** 2
        m = d2 <= 1.0
        t = rng.random() ** 0.78
        col = np.array(dark_rgb) * (1.0 - t) + np.array(bright_rgb) * t
        col *= rng.uniform(0.76, 1.24)
        vein = np.exp(-((uy / max(ry * 0.28, 1.0)) ** 2)) * 0.045
        rgba[m, 0] = np.clip(col[0] + vein[m], 0.01, 0.94)
        rgba[m, 1] = np.clip(col[1] + vein[m] * 1.15, 0.01, 0.94)
        rgba[m, 2] = np.clip(col[2] + vein[m] * 0.45, 0.01, 0.94)
        rgba[m, 3] = 1.0

    # Subtle tiny jasmine/garden floral accents on outer tips
    if floral_rgb is not None:
        for _ in range(8):
            ang_p = rng.uniform(0, math.tau)
            rad_p = rng.uniform(w * 0.14, w * 0.38)
            fx = w * 0.5 + math.cos(ang_p) * rad_p
            fy = h * 0.5 + math.sin(ang_p) * rad_p * 0.88
            for pet in range(4):
                pa = pet * (math.pi * 0.5) + rng.uniform(-0.2, 0.2)
                px = fx + math.cos(pa) * 4.2
                py = fy + math.sin(pa) * 4.2
                m = ((xx - px) ** 2 + (yy - py) ** 2) <= 13.0
                fv = rng.uniform(0.88, 1.08)
                rgba[m, 0] = np.clip(floral_rgb[0] * fv, 0.05, 0.98)
                rgba[m, 1] = np.clip(floral_rgb[1] * fv, 0.05, 0.98)
                rgba[m, 2] = np.clip(floral_rgb[2] * fv, 0.05, 0.98)
                rgba[m, 3] = 1.0

    tex_img = _save_np_image(rgba[::2, ::2, :], f"loc08_boxcard128_{name}", is_png=True)
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    ti = nt.nodes.new("ShaderNodeTexImage")
    ti.image = tex_img
    nt.links.new(ti.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(ti.outputs["Alpha"], bsdf.inputs["Alpha"])
    bsdf.inputs["Roughness"].default_value = 0.54
    mat.blend_method = "CLIP"
    mat.use_backface_culling = False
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
    tint: tuple = (0.88, 0.96, 0.98, 1.0),
    alpha: float = 0.09,
    roughness: float = 0.03,
    ior: float = 1.12,
) -> bpy.types.Material:
    """Crystal-clear architectural glass (Alpha=0.09, IOR=1.12) revealing warm interiors cleanly in Cycles & Godot."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = tint
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = 0.0
    bsdf.inputs["IOR"].default_value = ior
    bsdf.inputs["Alpha"].default_value = alpha
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.45
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = 0.14
        bsdf.inputs["Coat Roughness"].default_value = 0.03
    mat.blend_method = "BLEND"
    return mat


def make_solar_panel_mat(name: str = "MonocrystallineSolarPV") -> bpy.types.Material:
    """Procedural monocrystalline silicon PV solar panel with silver busbars, diamond chamfer corners & cell grid."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    w, h = 512, 512
    img = np.zeros((h, w, 3), dtype=np.float32)
    img[:, :] = [0.028, 0.055, 0.135]
    rng = np.random.default_rng(42)
    cols, rows = 6, 10
    cw, ch = w // cols, h // rows
    for r in range(rows):
        for c in range(cols):
            y0, y1 = r * ch, min((r + 1) * ch, h)
            x0, x1 = c * cw, min((c + 1) * cw, w)
            delta = rng.uniform(-0.010, 0.016)
            img[y0:y1, x0:x1, 0] = np.clip(0.030 + delta * 0.5, 0.01, 0.18)
            img[y0:y1, x0:x1, 1] = np.clip(0.060 + delta * 0.9, 0.02, 0.22)
            img[y0:y1, x0:x1, 2] = np.clip(0.145 + delta * 1.4, 0.05, 0.32)
            for fy in range(y0 + 4, y1 - 2, 5):
                img[fy : fy + 1, x0 + 3 : x1 - 3] = [0.14, 0.20, 0.30]
            for bx in (x0 + cw // 3, x0 + (2 * cw) // 3):
                img[y0 + 2 : y1 - 2, bx : bx + 2] = [0.58, 0.62, 0.70]
            img[y0 : y0 + 2, x0:x1] = [0.80, 0.84, 0.88]
            img[y0:y1, x0 : x0 + 2] = [0.80, 0.84, 0.88]
    img[:9, :] = [0.68, 0.72, 0.76]
    img[-9:, :] = [0.68, 0.72, 0.76]
    img[:, :9] = [0.68, 0.72, 0.76]
    img[:, -9:] = [0.68, 0.72, 0.76]

    tex_img = _save_np_image(img, "loc08_solar_pv_512", is_png=False)
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    ti = nt.nodes.new("ShaderNodeTexImage")
    ti.image = tex_img
    nt.links.new(ti.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Metallic"].default_value = 0.45
    bsdf.inputs["Roughness"].default_value = 0.12
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = 0.90
        bsdf.inputs["Coat Roughness"].default_value = 0.04
    return mat


def make_timber_plank_mat(
    name: str = "AgedDarkTimber",
    base_rgb: tuple = (0.24, 0.15, 0.09),
    roughness: float = 0.62,
    seed: int = 7,
    planks: int = 8,
    tex_size: int = 512,
) -> bpy.types.Material:
    """Photorealistic 512px aged Zimbabwean mukwa/teak wood-grain PBR (albedo + fibrous normal + roughness)."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    w = h = tex_size
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    alb = np.zeros((h, w, 3), dtype=np.float32)
    height = np.zeros((h, w), dtype=np.float32)
    rgh = np.full((h, w), roughness, dtype=np.float32)

    ph = h // planks
    for p in range(planks):
        y0, y1 = p * ph, min((p + 1) * ph, h)
        ys = yy[y0:y1] - y0
        xs = xx[y0:y1]
        shade = rng.uniform(0.80, 1.18)
        warm = rng.uniform(-0.02, 0.02)
        freq = rng.uniform(0.14, 0.24)
        phase = rng.uniform(0, math.tau)
        # Multi-harmonic wavy fibrous wood grain along X
        warp = (
            np.sin(xs * 0.012 + phase) * 3.8
            + np.sin(xs * 0.031 + phase * 1.7) * 1.4
            + np.cos(ys * 0.06 + xs * 0.008) * 1.8
        )
        rings = 0.5 + 0.5 * np.sin((ys * freq + warp))
        rings = np.power(rings, 0.72)
        # Fine parallel wood fibers (high-frequency longitudinal streaks)
        fiber_rows = rng.uniform(-0.10, 0.10, size=(y1 - y0, 1))
        fiber_micro = rng.uniform(-0.045, 0.045, size=(y1 - y0, w))
        # Subtle wood knot
        kx = rng.uniform(w * 0.15, w * 0.85)
        ky = rng.uniform((y1 - y0) * 0.25, (y1 - y0) * 0.75)
        kd = np.sqrt(((xs - kx) / 26.0) ** 2 + ((ys - ky) / 7.5) ** 2)
        knot = np.exp(-kd * kd * 2.2) * 0.35

        grain_val = np.clip(0.68 + 0.38 * rings + fiber_rows + fiber_micro - knot, 0.22, 1.28)
        # Slight weathered greying along edges
        edge_dist = np.minimum(ys, (y1 - y0 - 1) - ys)
        bevel_mask = np.clip(edge_dist / 3.0, 0.0, 1.0)
        for ch in range(3):
            c_base = base_rgb[ch] + (warm if ch == 0 else (-warm * 0.4 if ch == 2 else 0.0))
            alb[y0:y1, :, ch] = np.clip(c_base * shade * grain_val * (0.45 + 0.55 * bevel_mask), 0.015, 0.92)

        height[y0:y1] = np.clip((0.55 * rings + 0.35 * (0.5 + fiber_rows * 2.5) - knot * 0.6) * bevel_mask, 0.0, 1.0)
        rgh[y0:y1] = np.clip(roughness + (0.12 - 0.18 * rings) + (1.0 - bevel_mask) * 0.18, 0.42, 0.88)

        # Dark recessed plank seam & end-butt joint
        alb[y0 : min(h, y0 + 2), :] *= 0.28
        height[y0 : min(h, y0 + 2), :] = 0.0
        butt_x = int(rng.uniform(w * 0.12, w * 0.88))
        alb[y0:y1, butt_x : min(w, butt_x + 2)] *= 0.35
        height[y0:y1, butt_x : min(w, butt_x + 2)] = 0.05

    nrm = _height_to_normal(height, strength=3.2)
    # Downsample normal to 256px and roughness to 128px for compact <=2.4 MB GLB while keeping crisp albedo
    nrm_small = nrm[::2, ::2, :] if tex_size >= 512 else nrm
    rgh_small = rgh[::4, ::4] if tex_size >= 512 else rgh[::2, ::2]
    rgh_rgb = np.repeat(rgh_small[:, :, None], 3, axis=2)

    img_a = _save_np_image(alb, f"loc08_wood_{name}_alb", is_png=False, jpeg_quality=72)
    img_n = _save_np_image(nrm_small, f"loc08_wood_{name}_nrm", is_png=False, jpeg_quality=68, non_color=True)
    img_r = _save_np_image(rgh_rgb, f"loc08_wood_{name}_rgh_128", is_png=False, jpeg_quality=68, non_color=True)

    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    ta = nt.nodes.new("ShaderNodeTexImage")
    ta.image = img_a
    nt.links.new(ta.outputs["Color"], bsdf.inputs["Base Color"])

    tn = nt.nodes.new("ShaderNodeTexImage")
    tn.image = img_n
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nm.inputs["Strength"].default_value = 0.95
    nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])

    tr = nt.nodes.new("ShaderNodeTexImage")
    tr.image = img_r
    nt.links.new(tr.outputs["Color"], bsdf.inputs["Roughness"])
    bsdf.inputs["Metallic"].default_value = 0.0
    return mat


def make_bark_pbr_mat(
    name: str = "MsasaFurrowedBark",
    base_rgb: tuple = (0.19, 0.15, 0.11),
    seed: int = 17,
) -> bpy.types.Material:
    """Rough furrowed Zimbabwean Msasa/Jacaranda tree bark PBR (512px albedo + 256px normal + roughness)."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    w, h = 512, 512
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)

    # Braided vertical bark fissures & rough plates
    warp = (
        np.sin(yy * 0.025 + xx * 0.015) * 9.0
        + np.cos(yy * 0.065 - xx * 0.02) * 4.5
        + np.sin(yy * 0.14) * 2.0
    )
    ridge1 = np.abs(np.sin((xx + warp) * 0.085))
    ridge2 = np.abs(np.sin((xx * 1.9 - warp * 0.7) * 0.095 + 1.1))
    # Horizontal bark cracks breaking up vertical plates
    h_crack = 0.5 + 0.5 * np.sin(yy * 0.11 + np.sin(xx * 0.04) * 3.0)
    micro = rng.uniform(-0.12, 0.12, size=(h, w)).astype(np.float32)
    # Smooth micro slightly along Y
    micro = 0.5 * micro + 0.25 * np.roll(micro, 1, axis=0) + 0.25 * np.roll(micro, -1, axis=0)

    height = np.clip(0.55 * np.power(ridge1, 0.65) + 0.30 * ridge2 + 0.15 * h_crack + micro * 0.45, 0.0, 1.0)
    # Deep dark charcoal-brown furrows where height is low, warmer grey-brown plates + subtle pale lichen on crests
    alb = np.zeros((h, w, 3), dtype=np.float32)
    crevice = np.power(height, 1.35)
    lichen = np.clip((height - 0.76) * 3.2, 0.0, 1.0) * (0.5 + 0.5 * np.sin(xx * 0.05) * np.cos(yy * 0.04))
    for ch, (b_c, l_c) in enumerate(zip(base_rgb, (0.34, 0.33, 0.26))):
        col = b_c * (0.32 + 1.15 * crevice) + lichen * l_c * 0.42 + micro * 0.035
        alb[:, :, ch] = np.clip(col, 0.02, 0.72)

    nrm = _height_to_normal(height, strength=5.5)
    rgh = np.clip(0.96 - 0.14 * height, 0.76, 0.98)

    img_a = _save_np_image(alb, f"loc08_bark_{name}_alb", is_png=False, jpeg_quality=72)
    img_n = _save_np_image(nrm[::2, ::2, :], f"loc08_bark_{name}_nrm", is_png=False, jpeg_quality=68, non_color=True)
    img_r = _save_np_image(np.repeat(rgh[::4, ::4, None], 3, axis=2), f"loc08_bark_{name}_rgh_128", is_png=False, jpeg_quality=68, non_color=True)

    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    ta = nt.nodes.new("ShaderNodeTexImage")
    ta.image = img_a
    nt.links.new(ta.outputs["Color"], bsdf.inputs["Base Color"])

    tn = nt.nodes.new("ShaderNodeTexImage")
    tn.image = img_n
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nm.inputs["Strength"].default_value = 1.35
    nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])

    tr = nt.nodes.new("ShaderNodeTexImage")
    tr.image = img_r
    nt.links.new(tr.outputs["Color"], bsdf.inputs["Roughness"])
    bsdf.inputs["Metallic"].default_value = 0.0
    return mat


def make_leaf_card_mat(
    name: str = "MsasaLeafCard",
    leaf_rgb: tuple = (0.11, 0.26, 0.09),
    highlight_rgb: tuple = (0.24, 0.39, 0.12),
    blossom_rgb: tuple | None = None,
    seed: int = 11,
) -> bpy.types.Material:
    """High-detail 384px alpha-cutout multi-tone Msasa / Jacaranda sprig texture (115+ individual leaflets!)."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    w = h = 384
    rng = np.random.default_rng(seed)
    rgba = np.zeros((h, w, 4), dtype=np.float32)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)

    # Branching woody twig skeleton
    stem_x = w * 0.5 + np.sin(yy * 0.028) * 9.0
    stem_mask = (np.abs(xx - stem_x) < 3.6) & (yy > 32) & (yy < h - 10)
    rgba[stem_mask] = [0.20, 0.15, 0.10, 1.0]
    for side in (-1.0, 1.0):
        for ty in (110, 195, 275):
            # Diagonal side twigs
            t_mask = (
                (np.abs((yy - ty) + side * (xx - w * 0.5) * 0.58) < 2.2)
                & (side * (xx - w * 0.5) > 0)
                & (np.abs(xx - w * 0.5) < 128)
            )
            rgba[t_mask] = [0.21, 0.16, 0.10, 1.0]

    # Scatter 120 realistic pointed elliptical leaflets / blossoms
    for i in range(125):
        # Cluster organically around center and side twigs
        ang_pos = rng.uniform(0, math.tau)
        rad_pos = (rng.random() ** 0.62) * (w * 0.42)
        cx = w * 0.5 + math.cos(ang_pos) * rad_pos
        cy = h * 0.48 + math.sin(ang_pos) * rad_pos * 0.92
        ang = rng.uniform(0, math.pi)
        rx = rng.uniform(16.0, 30.0)
        ry = rng.uniform(5.8, 12.0)
        dx = xx - cx
        dy = yy - cy
        ux = dx * math.cos(ang) + dy * math.sin(ang)
        uy = -dx * math.sin(ang) + dy * math.cos(ang)
        # Pointed leaflet shape (almond/lanceolate curve)
        taper = 1.0 - 0.25 * np.abs(ux / max(rx, 1.0))
        dist2 = (ux / rx) ** 2 + (uy / np.maximum(ry * taper, 1.0)) ** 2
        mask = dist2 <= 1.0

        if blossom_rgb is not None and rng.random() < 0.52:
            # Multi-tone violet/lavender Jacaranda petals
            b_var = rng.uniform(0.75, 1.28)
            col = np.array([
                blossom_rgb[0] * b_var + rng.uniform(-0.04, 0.06),
                blossom_rgb[1] * b_var + rng.uniform(-0.03, 0.05),
                blossom_rgb[2] * b_var + rng.uniform(-0.04, 0.08),
            ])
        else:
            mix_t = rng.random()
            base_c = np.array(leaf_rgb) * (1.0 - mix_t) + np.array(highlight_rgb) * mix_t
            col = base_c * rng.uniform(0.72, 1.24)

        # Midrib vein + subtle tip brightening
        vein = np.exp(-((uy / max(ry * 0.22, 1.0)) ** 2)) * 0.055
        tip_light = np.clip((ux / rx) * 0.04, -0.03, 0.05)
        rgba[mask, 0] = np.clip(col[0] + vein[mask] + tip_light[mask], 0.01, 0.96)
        rgba[mask, 1] = np.clip(col[1] + vein[mask] * 1.15 + tip_light[mask], 0.01, 0.96)
        rgba[mask, 2] = np.clip(col[2] + vein[mask] * 0.55 + tip_light[mask] * 0.4, 0.01, 0.96)
        rgba[mask, 3] = 1.0

    tex_img = _save_np_image(rgba[::2, ::2, :], f"loc08_leaf192_{name}", is_png=True)
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    ti = nt.nodes.new("ShaderNodeTexImage")
    ti.image = tex_img
    nt.links.new(ti.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(ti.outputs["Alpha"], bsdf.inputs["Alpha"])
    bsdf.inputs["Roughness"].default_value = 0.56
    mat.blend_method = "CLIP"
    mat.use_backface_culling = False
    return mat


def make_shrub_card_mat(
    name: str = "AgapanthusShrubCard",
    leaf_rgb: tuple = (0.10, 0.28, 0.09),
    flower_rgb: tuple | None = (0.34, 0.36, 0.78),
    seed: int = 83,
) -> bpy.types.Material:
    """Alpha-cutout ornamental garden shrub / agapanthus clump texture for Highlands flowerbeds."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    w = h = 256
    rng = np.random.default_rng(seed)
    rgba = np.zeros((h, w, 4), dtype=np.float32)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)

    # Arching strappy green blades fanning from bottom center
    for i in range(42):
        ang = rng.uniform(-1.18, 1.18)
        blen = rng.uniform(100.0, 195.0)
        bw = rng.uniform(5.5, 11.0)
        cx = w * 0.5 + rng.uniform(-34, 34)
        cy = h - 12.0
        dx = xx - cx
        dy = cy - yy
        # Parabolic arch
        s = (dx * math.sin(ang) + dy * math.cos(ang)) / max(blen, 1.0)
        t = dx * math.cos(ang) - dy * math.sin(ang) - (s * s) * 28.0 * math.sin(ang)
        width_s = bw * np.clip(1.0 - s * 0.85, 0.05, 1.0)
        mask = (s >= 0.0) & (s <= 1.0) & (np.abs(t) <= width_s)
        shade = rng.uniform(0.75, 1.25)
        rgba[mask, 0] = np.clip(leaf_rgb[0] * shade, 0.01, 0.9)
        rgba[mask, 1] = np.clip(leaf_rgb[1] * shade, 0.01, 0.9)
        rgba[mask, 2] = np.clip(leaf_rgb[2] * shade, 0.01, 0.9)
        rgba[mask, 3] = 1.0

    # Optional blue-violet Agapanthus / Bougainvillea umbel flower heads on tall stalks
    if flower_rgb is not None:
        for fi in range(4):
            fx = w * (0.24 + fi * 0.17) + rng.uniform(-12, 12)
            fy = rng.uniform(34, 72)
            # Stalk
            st_mask = (np.abs(xx - fx) < 2.2) & (yy > fy) & (yy < h - 14)
            rgba[st_mask] = [leaf_rgb[0] * 0.9, leaf_rgb[1] * 1.05, leaf_rgb[2] * 0.9, 1.0]
            # Flower umbel florets
            for k in range(20):
                px = fx + rng.uniform(-22, 22)
                py = fy + rng.uniform(-18, 18)
                r2 = (xx - px) ** 2 + (yy - py) ** 2
                m = r2 <= rng.uniform(22.0, 56.0)
                fvar = rng.uniform(0.82, 1.22)
                rgba[m, 0] = np.clip(flower_rgb[0] * fvar, 0.02, 0.98)
                rgba[m, 1] = np.clip(flower_rgb[1] * fvar, 0.02, 0.98)
                rgba[m, 2] = np.clip(flower_rgb[2] * fvar, 0.02, 0.98)
                rgba[m, 3] = 1.0

    tex_img = _save_np_image(rgba[::2, ::2, :], f"loc08_shrub128_{name}", is_png=True)
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    ti = nt.nodes.new("ShaderNodeTexImage")
    ti.image = tex_img
    nt.links.new(ti.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(ti.outputs["Alpha"], bsdf.inputs["Alpha"])
    bsdf.inputs["Roughness"].default_value = 0.58
    mat.blend_method = "CLIP"
    mat.use_backface_culling = False
    return mat


def make_chalkboard_mat(name: str = "ChalkboardSlate") -> bpy.types.Material:
    """Subtle chalk-dusted matte blackboard PBR for Queen of Hearts craft bar menu boards."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    w, h = 256, 256
    rng = np.random.default_rng(99)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    dust = 0.5 + 0.5 * np.sin(xx * 0.04) * np.cos(yy * 0.05)
    noise = rng.uniform(-0.015, 0.015, size=(h, w))
    base = np.clip(0.055 + 0.032 * dust + noise, 0.02, 0.14)
    alb = np.stack([base * 0.95, base * 1.0, base * 1.04], axis=-1)
    # Subtle chalk border line
    alb[10:13, 10:-10] = [0.76, 0.74, 0.68]
    alb[-13:-10, 10:-10] = [0.76, 0.74, 0.68]
    alb[10:-10, 10:13] = [0.76, 0.74, 0.68]
    alb[10:-10, -13:-10] = [0.76, 0.74, 0.68]
    # Horizontal menu divider chalk dashes
    alb[68:70, 28:-28] = [0.68, 0.58, 0.36]
    tex_img = _save_np_image(alb, f"loc08_chalk_{name}", is_png=False, jpeg_quality=76)
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    ti = nt.nodes.new("ShaderNodeTexImage")
    ti.image = tex_img
    nt.links.new(ti.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.88
    return mat


def make_chitenge_fabric_mat(
    name: str,
    bg_rgb: tuple,
    accent1_rgb: tuple,
    accent2_rgb: tuple,
    seed: int = 15,
) -> bpy.types.Material:
    """Authentic vibrant Zimbabwean/Southern African chitenge geometric wax-print fabric texture."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    w = h = 256
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    alb = np.zeros((h, w, 3), dtype=np.float32)
    alb[:, :] = bg_rgb
    # Geometric diamond & concentric ring wax-print pattern
    gx = (xx % 64.0) - 32.0
    gy = (yy % 64.0) - 32.0
    diam = np.abs(gx) + np.abs(gy)
    ring = np.sqrt(gx * gx + gy * gy)
    m1 = (diam > 18.0) & (diam < 25.0)
    m2 = (ring < 11.0) | ((ring > 28.0) & (ring < 32.0))
    m3 = (np.abs(gx) < 2.5) | (np.abs(gy) < 2.5)
    alb[m1] = accent1_rgb
    alb[m2] = accent2_rgb
    alb[m3 & ~m2] = np.array(accent1_rgb) * 0.72
    # Subtle woven cotton micro-texture
    weave = 0.94 + 0.06 * np.sin(xx * 1.5) * np.sin(yy * 1.5)
    alb = np.clip(alb * weave[:, :, None], 0.02, 0.98)
    tex_img = _save_np_image(alb, f"loc08_chitenge_{name}", is_png=False, jpeg_quality=76)
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    ti = nt.nodes.new("ShaderNodeTexImage")
    ti.image = tex_img
    nt.links.new(ti.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.84
    return mat


def make_roof_tile_mat(
    name: str = "HarareConcreteRoofTile",
    base_rgb: tuple = (0.76, 0.73, 0.66),
    seed: int = 37,
) -> bpy.types.Material:
    """Authentic Harare low-pitched light warm-sand concrete roof tile PBR (courses + double-Roman ribs + normal)."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    w = h = 512
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)

    rows = 12
    cols = 16
    rh = h / rows
    cw = w / cols
    row_f = (yy % rh) / rh
    col_f = (xx % cw) / cw

    # Corrugated double-Roman sinusoidal rib profile across each tile + overlapping course step along Y
    rib = 0.5 + 0.5 * np.sin(col_f * math.tau * 2.0 - 0.5)
    course_overlap = np.clip(row_f * 1.15, 0.0, 1.0)
    # Shadow step under each overlapping tile nose
    nose_shadow = np.where(row_f < 0.14, 0.55 + 0.45 * (row_f / 0.14), 1.0)

    # Subtle per-tile tonal variation + subtle Harare dust/lichen patina
    row_idx = np.floor(yy / rh).astype(np.int32)
    col_idx = np.floor(xx / cw).astype(np.int32)
    tile_tone = rng.uniform(0.92, 1.08, size=(rows + 1, cols + 1)).astype(np.float32)
    tone_map = tile_tone[row_idx, col_idx]
    speckle = rng.uniform(-0.035, 0.035, size=(h, w)).astype(np.float32)

    height = np.clip(0.42 * rib + 0.45 * course_overlap + speckle * 0.4, 0.0, 1.0)
    alb = np.zeros((h, w, 3), dtype=np.float32)
    shade = (0.82 + 0.24 * rib) * nose_shadow * tone_map + speckle
    for ch in range(3):
        alb[:, :, ch] = np.clip(base_rgb[ch] * shade, 0.05, 0.96)

    nrm = _height_to_normal(height, strength=4.2)
    img_a = _save_np_image(alb, f"loc08_rooftile_{name}_alb", is_png=False, jpeg_quality=76)
    img_n = _save_np_image(nrm[::2, ::2, :], f"loc08_rooftile_{name}_nrm", is_png=False, jpeg_quality=72, non_color=True)

    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (1.6, 1.6, 1.0)
    nt.links.new(tc.outputs["UV"], mp.inputs["Vector"])

    ta = nt.nodes.new("ShaderNodeTexImage")
    ta.image = img_a
    nt.links.new(mp.outputs["Vector"], ta.inputs["Vector"])
    nt.links.new(ta.outputs["Color"], bsdf.inputs["Base Color"])

    tn = nt.nodes.new("ShaderNodeTexImage")
    tn.image = img_n
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nm.inputs["Strength"].default_value = 1.10
    nt.links.new(mp.outputs["Vector"], tn.inputs["Vector"])
    nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])

    bsdf.inputs["Roughness"].default_value = 0.78
    bsdf.inputs["Metallic"].default_value = 0.0
    return mat


def make_boxwood_hedge_mat(
    name: str = "TrimmedBoxwoodHedge",
    dark_rgb: tuple = (0.06, 0.19, 0.04),
    bright_rgb: tuple = (0.28, 0.48, 0.09),
    seed: int = 64,
) -> bpy.types.Material:
    """Dense leafy clipped boxwood hedge & topiary PBR (multi-tone tiny oval leaves + relief normal)."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    w = h = 384
    rng = np.random.default_rng(seed)
    alb = np.zeros((h, w, 3), dtype=np.float32)
    alb[:, :] = np.array(dark_rgb) * 0.55
    height = np.full((h, w), 0.15, dtype=np.float32)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)

    # Layer 900 overlapping tiny oval boxwood leaves for organic clipped-hedge micro-texture
    for _ in range(950):
        cx = rng.uniform(0, w)
        cy = rng.uniform(0, h)
        rx = rng.uniform(5.0, 10.5)
        ry = rng.uniform(3.2, 6.2)
        ang = rng.uniform(0, math.pi)
        ca, sa = math.cos(ang), math.sin(ang)
        # Wrapped distances for seamless tiling
        dx = ((xx - cx + w * 0.5) % w) - w * 0.5
        dy = ((yy - cy + h * 0.5) % h) - h * 0.5
        ux = dx * ca + dy * sa
        uy = -dx * sa + dy * ca
        d2 = (ux / rx) ** 2 + (uy / ry) ** 2
        m = d2 <= 1.0
        t = rng.random() ** 0.75
        col = np.array(dark_rgb) * (1.0 - t) + np.array(bright_rgb) * t
        col *= rng.uniform(0.80, 1.20)
        alb[m] = np.clip(col, 0.02, 0.92)
        height[m] = np.clip(0.45 + 0.55 * (1.0 - d2[m]) * (0.6 + 0.4 * t), 0.0, 1.0)

    nrm = _height_to_normal(height, strength=4.5)
    img_a = _save_np_image(alb, f"loc08_boxwood_{name}_alb", is_png=False, jpeg_quality=76)
    img_n = _save_np_image(nrm[::2, ::2, :], f"loc08_boxwood_{name}_nrm", is_png=False, jpeg_quality=72, non_color=True)

    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (2.2, 2.2, 1.0)
    nt.links.new(tc.outputs["UV"], mp.inputs["Vector"])

    ta = nt.nodes.new("ShaderNodeTexImage")
    ta.image = img_a
    nt.links.new(mp.outputs["Vector"], ta.inputs["Vector"])
    nt.links.new(ta.outputs["Color"], bsdf.inputs["Base Color"])

    tn = nt.nodes.new("ShaderNodeTexImage")
    tn.image = img_n
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nm.inputs["Strength"].default_value = 1.25
    nt.links.new(mp.outputs["Vector"], tn.inputs["Vector"])
    nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])

    bsdf.inputs["Roughness"].default_value = 0.64
    return mat


def make_weathered_metal_mat(
    name: str,
    base_rgb: tuple = (0.84, 0.60, 0.07),
    metallic: float = 0.42,
    roughness: float = 0.38,
    grime: float = 0.25,
    seed: int = 88,
) -> bpy.types.Material:
    """Weathered industrial painted/brushed metal PBR (256px brushed streak + edge grime albedo & roughness)."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    w = h = 256
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    streak = rng.uniform(-0.04, 0.04, size=(h, 1)) + rng.uniform(-0.025, 0.025, size=(h, w))
    mottle = 0.5 + 0.5 * np.sin(xx * 0.05 + np.sin(yy * 0.04) * 2.0) * np.cos(yy * 0.06)
    drip = np.exp(-yy / (h * 0.35)) * np.clip(np.sin(xx * 0.14) * 0.5 + 0.5, 0.0, 1.0) * grime
    bot_dust = np.exp(-(h - 1 - yy) / (h * 0.20)) * grime * 0.85

    alb = np.zeros((h, w, 3), dtype=np.float32)
    for ch in range(3):
        c = base_rgb[ch] * (0.90 + 0.16 * mottle + streak)
        c = c * (1.0 - drip * 0.42) * (1.0 - bot_dust * 0.38) + bot_dust * 0.12
        alb[:, :, ch] = np.clip(c, 0.02, 0.96)
    rgh = np.clip(roughness + (0.14 * mottle) + drip * 0.22 + bot_dust * 0.26, 0.14, 0.92)
    height = np.clip(0.5 + streak * 3.0 + mottle * 0.18, 0.0, 1.0)
    nrm = _height_to_normal(height, strength=1.8)

    img_a = _save_np_image(alb, f"loc08_metal_{name}_alb", is_png=False, jpeg_quality=76)
    img_n = _save_np_image(nrm, f"loc08_metal_{name}_nrm", is_png=False, jpeg_quality=72, non_color=True)
    img_r = _save_np_image(np.repeat(rgh[:, :, None], 3, axis=2), f"loc08_metal_{name}_rgh", is_png=False, jpeg_quality=70, non_color=True)

    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    ta = nt.nodes.new("ShaderNodeTexImage")
    ta.image = img_a
    nt.links.new(ta.outputs["Color"], bsdf.inputs["Base Color"])
    tn = nt.nodes.new("ShaderNodeTexImage")
    tn.image = img_n
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nm.inputs["Strength"].default_value = 0.55
    nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    tr = nt.nodes.new("ShaderNodeTexImage")
    tr.image = img_r
    nt.links.new(tr.outputs["Color"], bsdf.inputs["Roughness"])
    bsdf.inputs["Metallic"].default_value = metallic
    return mat


# ---------------------------------------------------------------------------
# Real 3D Extruded TTF Lettering (DejaVuSerif-Bold / DejaVuSans-Bold)
# ---------------------------------------------------------------------------

_LOADED_FONTS: dict[str, bpy.types.VectorFont] = {}


def _get_font(font_path: str) -> bpy.types.VectorFont:
    # Reload per scene since clear_scene() wipes bpy.data.fonts
    for f in bpy.data.fonts:
        if f.filepath == font_path:
            return f
    return bpy.data.fonts.load(font_path)


def add_3d_text(
    name: str,
    text: str,
    loc: tuple,
    mat: bpy.types.Material,
    size: float = 0.36,
    extrude: float = 0.018,
    font_path: str = FONT_SANS_BOLD,
    rot: tuple = (math.radians(90.0), 0.0, 0.0),
    space_char: float = 1.04,
    resolution: int = 1,
    bevel: float = 0.0,
    parent: bpy.types.Object | None = None,
) -> bpy.types.Object:
    """Create crisp real 3D extruded TTF lettering mesh (default rot faces South / -Y in Blender = +Z in Godot)."""
    font_curve = bpy.data.curves.new(type="FONT", name=f"_fcurve_{name}")
    font_curve.body = text
    font_curve.font = _get_font(font_path)
    font_curve.size = size
    font_curve.align_x = "CENTER"
    font_curve.align_y = "CENTER"
    font_curve.space_character = space_char
    font_curve.extrude = 0.0 if size < 0.55 else extrude * 0.6
    font_curve.bevel_depth = 0.0
    font_curve.bevel_resolution = 0
    font_curve.resolution_u = min(resolution, 1)

    tmp_obj = bpy.data.objects.new(f"_ftmp_{name}", font_curve)
    bpy.context.collection.objects.link(tmp_obj)
    depsgraph = bpy.context.evaluated_depsgraph_get()
    eval_obj = tmp_obj.evaluated_get(depsgraph)
    mesh = bpy.data.meshes.new_from_object(eval_obj, preserve_all_data_layers=False, depsgraph=depsgraph)
    mesh.name = name

    bpy.data.objects.remove(tmp_obj, do_unlink=True)
    bpy.data.curves.remove(font_curve, do_unlink=True)

    # Ensure UV layer exists & weld duplicate extruded glyph vertices for ultra-compact glTF
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0015)
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(5.0), verts=bm.verts, edges=bm.edges)
    _apply_box_uvs(bm, 1.0)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = loc
    obj.rotation_euler = rot
    obj.data.materials.append(mat)
    if parent is not None:
        obj.parent = parent
    return obj


# ---------------------------------------------------------------------------
# Geometry Primitives with Automatic Box/Cylindrical UVs & Bevel Trim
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


def _apply_cylindrical_uvs(bm: bmesh.types.BMesh, u_scale: float = 1.0, v_scale: float = 0.5) -> None:
    uv_layer = bm.loops.layers.uv.verify()
    for f in bm.faces:
        for loop in f.loops:
            co = loop.vert.co
            ang = math.atan2(co.y, co.x)
            u = (ang / math.tau + 0.5) * u_scale
            v = co.z * v_scale
            loop[uv_layer].uv = (u, v)


def _apply_planar_face_uvs(bm: bmesh.types.BMesh, sx: float, sy: float, sz: float) -> None:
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
    smooth: bool = True,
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
    _apply_cylindrical_uvs(bm, u_scale=max(1.0, round(radius * 6.0)), v_scale=uv_scale)
    bm.to_mesh(mesh)
    bm.free()
    obj.location = loc
    obj.rotation_euler = rot
    obj.data.materials.append(mat)
    if smooth:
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
    radius2: float | None = None,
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
        radius2=radius2,
        depth=length,
        mat=mat,
        rot=tuple(quat.to_euler()),
        segments=segments,
        parent=parent,
    )


def _bm_add_tapered_limb(
    bm: bmesh.types.BMesh,
    pts: list[Vector],
    radii: list[float],
    segments: int = 8,
    uv_v_scale: float = 0.65,
) -> None:
    """Append a continuous gnarled tapered multi-segment limb with cylindrical bark UVs into bm."""
    uv_layer = bm.loops.layers.uv.verify()
    rings = []
    cum_len = 0.0
    ring_vs = []
    for idx, (pt, rad) in enumerate(zip(pts, radii)):
        if idx == 0:
            tangent = (pts[1] - pts[0]).normalized()
        elif idx == len(pts) - 1:
            tangent = (pts[-1] - pts[-2]).normalized()
        else:
            tangent = (pts[idx + 1] - pts[idx - 1]).normalized()
            cum_len += (pts[idx] - pts[idx - 1]).length
        if idx == len(pts) - 1 and idx > 0:
            cum_len += (pts[idx] - pts[idx - 1]).length
        ring_vs.append(cum_len * uv_v_scale)
        ref = Vector((1.0, 0.0, 0.0)) if abs(tangent.x) < 0.85 else Vector((0.0, 1.0, 0.0))
        u_axis = tangent.cross(ref).normalized()
        v_axis = tangent.cross(u_axis).normalized()
        ring = []
        for s in range(segments):
            a = (s / segments) * math.tau
            # Slight organic bark irregularity on lower trunk
            flute = 1.0 + (0.12 * math.sin(a * 3.0 + idx) if idx == 0 else 0.04 * math.sin(a * 4.0 + idx))
            p = pt + (u_axis * math.cos(a) + v_axis * math.sin(a)) * (rad * flute)
            ring.append(bm.verts.new(p))
        rings.append(ring)

    for i in range(len(rings) - 1):
        r0, r1 = rings[i], rings[i + 1]
        v0, v1 = ring_vs[i], ring_vs[i + 1]
        for s in range(segments):
            sn = (s + 1) % segments
            f = bm.faces.new([r0[s], r0[sn], r1[sn], r1[s]])
            f.smooth = True
            u0 = (s / segments) * 2.0
            u1 = ((s + 1) / segments) * 2.0
            for loop, uv in zip(f.loops, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]):
                loop[uv_layer].uv = uv
    # Cap tip
    if len(rings[-1]) >= 3:
        f_top = bm.faces.new(rings[-1])
        for loop in f_top.loops:
            loop[uv_layer].uv = (0.5, ring_vs[-1])


def add_leaf_card_tree(
    name: str,
    base_loc: tuple,
    bark_mat: bpy.types.Material,
    leaf_mat: bpy.types.Material,
    height: float = 6.4,
    canopy_radius: float = 2.9,
    seed: int = 101,
    parent: bpy.types.Object | None = None,
) -> bpy.types.Object:
    """Photorealistic gnarled forked-trunk tree with furrowed bark PBR + lush crossed alpha leaf-card canopy."""
    rng = random.Random(seed)
    root = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(root)
    root.location = base_loc
    if parent is not None:
        root.parent = parent

    scale_h = height / 6.2
    trunk_h = height * 0.42

    # Build a SINGLE merged gnarled bark mesh for root flare + crooked trunk + primary & forked secondary limbs!
    bark_mesh = bpy.data.meshes.new(f"{name}_BarkWood")
    bark_obj = bpy.data.objects.new(f"{name}_BarkWood", bark_mesh)
    bpy.context.collection.objects.link(bark_obj)
    bark_obj.parent = root
    bm_bark = bmesh.new()

    lean_x = rng.uniform(-0.18, 0.18)
    lean_y = rng.uniform(-0.18, 0.18)
    trunk_pts = [
        Vector((0.0, 0.0, -0.05)),
        Vector((lean_x * 0.25, lean_y * 0.25, trunk_h * 0.28)),
        Vector((lean_x * 0.72 + rng.uniform(-0.08, 0.08), lean_y * 0.72 + rng.uniform(-0.08, 0.08), trunk_h * 0.65)),
        Vector((lean_x, lean_y, trunk_h)),
    ]
    trunk_r = [0.34 * scale_h, 0.23 * scale_h, 0.19 * scale_h, 0.16 * scale_h]
    _bm_add_tapered_limb(bm_bark, trunk_pts, trunk_r, segments=9, uv_v_scale=0.75)

    # Root buttress flares at ground
    for ri in range(4):
        ra = (ri / 4.0) * math.tau + rng.uniform(-0.3, 0.3)
        r_pts = [
            Vector((math.cos(ra) * 0.42 * scale_h, math.sin(ra) * 0.42 * scale_h, -0.04)),
            Vector((math.cos(ra) * 0.22 * scale_h, math.sin(ra) * 0.22 * scale_h, 0.28 * scale_h)),
            Vector((lean_x * 0.15, lean_y * 0.15, 0.68 * scale_h)),
        ]
        _bm_add_tapered_limb(bm_bark, r_pts, [0.11 * scale_h, 0.10 * scale_h, 0.08 * scale_h], segments=6)

    branch_tips: list[Vector] = []
    n_branches = 6
    crown_base = trunk_pts[-1] - Vector((0.0, 0.0, 0.14))
    for bi in range(n_branches):
        az = (bi / n_branches) * math.tau + rng.uniform(-0.24, 0.24)
        elev = rng.uniform(0.42, 0.78)
        blen = canopy_radius * rng.uniform(0.76, 1.08)
        mid_pt = crown_base + Vector((
            math.cos(az) * blen * 0.48 + rng.uniform(-0.18, 0.18),
            math.sin(az) * blen * 0.48 + rng.uniform(-0.18, 0.18),
            blen * elev * 0.56,
        ))
        end_pt = crown_base + Vector((
            math.cos(az) * blen,
            math.sin(az) * blen,
            blen * elev,
        ))
        _bm_add_tapered_limb(bm_bark, [crown_base, mid_pt, end_pt], [0.11 * scale_h, 0.078 * scale_h, 0.045 * scale_h], segments=6)
        branch_tips.append(end_pt)
        branch_tips.append(mid_pt + Vector((0.0, 0.0, 0.35)))

        # Two forked sub-branches per primary limb (authentic Msasa umbrella fork!)
        for fork_sign in (-1.0, 1.0):
            az2 = az + fork_sign * rng.uniform(0.35, 0.75)
            s_len = blen * rng.uniform(0.42, 0.62)
            p_fork = mid_pt.lerp(end_pt, rng.uniform(0.45, 0.85))
            p_tip = p_fork + Vector((
                math.cos(az2) * s_len,
                math.sin(az2) * s_len,
                s_len * rng.uniform(0.28, 0.52),
            ))
            _bm_add_tapered_limb(bm_bark, [p_fork, p_tip], [0.052 * scale_h, 0.024 * scale_h], segments=5)
            branch_tips.append(p_tip)

    # Central leader branch up to crown apex
    apex_mid = crown_base + Vector((rng.uniform(-0.2, 0.2), rng.uniform(-0.2, 0.2), height * 0.26))
    apex_top = crown_base + Vector((rng.uniform(-0.25, 0.25), rng.uniform(-0.25, 0.25), height * 0.46))
    _bm_add_tapered_limb(bm_bark, [crown_base, apex_mid, apex_top], [0.10 * scale_h, 0.065 * scale_h, 0.03 * scale_h], segments=6)
    branch_tips.append(apex_top)

    bm_bark.to_mesh(bark_mesh)
    bm_bark.free()
    bark_obj.data.materials.append(bark_mat)

    # Build lush crossed alpha leaf-card canopy sprays around all branch tips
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
        for loop, uv in zip(face.loops, [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]):
            loop[uv_layer].uv = uv

    for tip in branch_tips:
        for k in range(3):
            jitter = Vector((rng.uniform(-0.58, 0.58), rng.uniform(-0.58, 0.58), rng.uniform(-0.28, 0.42)))
            cw = rng.uniform(1.25, 1.90) * (canopy_radius / 2.7)
            ch = rng.uniform(1.10, 1.65) * (canopy_radius / 2.7)
            e1 = Euler((rng.uniform(-0.42, 0.42), rng.uniform(-0.35, 0.35), rng.uniform(0, math.tau)))
            e2 = Euler((e1.x + rng.uniform(-0.28, 0.28), e1.y + 0.58, e1.z + math.pi * 0.5))
            e3 = Euler((math.radians(rng.uniform(55, 82)), rng.uniform(-0.25, 0.25), rng.uniform(0, math.tau)))
            _add_card(tip + jitter, cw, ch, e1)
            _add_card(tip + jitter, cw * 0.90, ch * 0.90, e2)
            if k == 0:
                _add_card(tip + jitter + Vector((0, 0, 0.18)), cw * 0.95, ch * 0.95, e3)

    bm.to_mesh(mesh)
    bm.free()
    canopy_obj.data.materials.append(leaf_mat)
    return root


def add_shrub_cluster(
    name: str,
    centers: list[tuple],
    shrub_mat: bpy.types.Material,
    radius: float = 0.55,
    height: float = 0.65,
    seed: int = 31,
    parent: bpy.types.Object | None = None,
) -> bpy.types.Object:
    """Single batched mesh of crossed alpha leaf-card ornamental shrubs / agapanthus tufts."""
    rng = random.Random(seed)
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    if parent is not None:
        obj.parent = parent
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.verify()

    for cx, cy, cz in centers:
        c_vec = Vector((cx, cy, cz + height * 0.48))
        sc = rng.uniform(0.82, 1.22)
        hw = radius * sc
        hh = height * 0.52 * sc
        base_yaw = rng.uniform(0, math.tau)
        for ci in range(3):
            yaw = base_yaw + ci * (math.pi / 3.0) + rng.uniform(-0.15, 0.15)
            tilt = rng.uniform(-0.16, 0.16)
            rm = Euler((tilt, 0.0, yaw)).to_matrix()
            corners = [Vector((-hw, 0, -hh)), Vector((hw, 0, -hh)), Vector((hw, 0, hh)), Vector((-hw, 0, hh))]
            verts = [bm.verts.new(c_vec + rm @ v) for v in corners]
            face = bm.faces.new(verts)
            for loop, uv in zip(face.loops, [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]):
                loop[uv_layer].uv = uv

    bm.to_mesh(mesh)
    bm.free()
    obj.data.materials.append(shrub_mat)
    return obj


def add_hipped_roof(
    name: str,
    loc: tuple,
    size_x: float,
    size_y: float,
    peak_h: float,
    mat_tile: bpy.types.Material,
    mat_fascia: bpy.types.Material,
    mat_soffit: bpy.types.Material | None = None,
    ridge_frac: float = 0.45,
    eave_thick: float = 0.16,
    parent: bpy.types.Object | None = None,
) -> bpy.types.Object:
    """Build an authentic low-pitched Harare hipped concrete-tile roof with wide eaves, fascia & ridge cap."""
    root = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(root)
    root.location = loc
    if parent is not None:
        root.parent = parent

    hx, hy = size_x * 0.5, size_y * 0.5
    if size_x >= size_y:
        rx = max(0.05, (size_x - size_y * (1.0 - ridge_frac)) * 0.5)
        ry = 0.02
    else:
        rx = 0.02
        ry = max(0.05, (size_y - size_x * (1.0 - ridge_frac)) * 0.5)

    mesh = bpy.data.meshes.new(f"{name}_Tiles")
    obj = bpy.data.objects.new(f"{name}_Tiles", mesh)
    bpy.context.collection.objects.link(obj)
    obj.parent = root
    bm = bmesh.new()

    b0 = bm.verts.new((-hx, -hy, 0.0))
    b1 = bm.verts.new((hx, -hy, 0.0))
    b2 = bm.verts.new((hx, hy, 0.0))
    b3 = bm.verts.new((-hx, hy, 0.0))
    if size_x >= size_y:
        t0 = bm.verts.new((-rx, 0.0, peak_h))
        t1 = bm.verts.new((rx, 0.0, peak_h))
        faces = [
            bm.faces.new([b0, b1, t1, t0]),  # South slope
            bm.faces.new([b1, b2, t1]),      # East hip
            bm.faces.new([b2, b3, t0, t1]),  # North slope
            bm.faces.new([b3, b0, t0]),      # West hip
        ]
    else:
        t0 = bm.verts.new((0.0, -ry, peak_h))
        t1 = bm.verts.new((0.0, ry, peak_h))
        faces = [
            bm.faces.new([b0, b1, t0]),
            bm.faces.new([b1, b2, t1, t0]),
            bm.faces.new([b2, b3, t1]),
            bm.faces.new([b3, b0, t0, t1]),
        ]
    bm.faces.new([b3, b2, b1, b0])  # Underside

    uv_layer = bm.loops.layers.uv.verify()
    for f in faces:
        # Project UVs cleanly along slope plane so tile courses run horizontally!
        n = f.normal
        if abs(n.y) >= abs(n.x):
            for loop in f.loops:
                co = loop.vert.co
                loop[uv_layer].uv = (co.x * 0.35, math.hypot(co.y, co.z) * 0.42)
        else:
            for loop in f.loops:
                co = loop.vert.co
                loop[uv_layer].uv = (co.y * 0.35, math.hypot(co.x, co.z) * 0.42)

    bm.to_mesh(mesh)
    bm.free()
    obj.data.materials.append(mat_tile)

    # Clean eaves fascia gutter trim & soffit board
    add_box(f"{name}_Fascia", (0.0, 0.0, -eave_thick * 0.45), (size_x + 0.08, size_y + 0.08, eave_thick), mat_fascia, bevel=0.015, parent=root)
    if mat_soffit is not None:
        add_box(f"{name}_Soffit", (0.0, 0.0, -eave_thick * 0.85), (size_x - 0.10, size_y - 0.10, 0.04), mat_soffit, uv_scale=0.45, parent=root)
    # Ridge cap beam
    if size_x >= size_y:
        add_box(f"{name}_RidgeCap", (0.0, 0.0, peak_h + 0.03), (rx * 2.04, 0.22, 0.10), mat_tile, bevel=0.02, parent=root)
    else:
        add_box(f"{name}_RidgeCap", (0.0, 0.0, peak_h + 0.03), (0.22, ry * 2.04, 0.10), mat_tile, bevel=0.02, parent=root)
    return root


def add_agave_rosette(
    name: str,
    centers: list[tuple],
    mat_leaf: bpy.types.Material,
    radius: float = 0.65,
    seed: int = 123,
    parent: bpy.types.Object | None = None,
) -> bpy.types.Object:
    """Sculpted 3D blue-green agave rosettes (authentic Harare SBM residence landscaping!)."""
    rng = random.Random(seed)
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    if parent is not None:
        obj.parent = parent
    bm = bmesh.new()

    for cx, cy, cz in centers:
        sc = rng.uniform(0.78, 1.25)
        rad = radius * sc
        # 3 concentric tiers of curved sword-shaped fleshy leaves
        for tier, (n_blades, elev_deg, blen_f, bw_f) in enumerate([
            (9, 18.0, 1.00, 0.22),
            (7, 44.0, 0.84, 0.19),
            (5, 70.0, 0.64, 0.16),
        ]):
            phase = rng.uniform(0, math.tau)
            for bi in range(n_blades):
                az = phase + (bi / n_blades) * math.tau + rng.uniform(-0.14, 0.14)
                el = math.radians(elev_deg + rng.uniform(-6.0, 6.0))
                blen = rad * blen_f * rng.uniform(0.88, 1.12)
                bw = rad * bw_f
                ca, sa = math.cos(az), math.sin(az)
                tx, ty = -sa, ca  # tangent
                # 4 cross-sections from base to sharp tip with gentle outward arch
                secs = [
                    (0.0, 0.0, bw * 0.45, 0.025),
                    (0.38, 0.04, bw * 0.56, 0.020),
                    (0.74, 0.02, bw * 0.34, 0.012),
                    (1.00, -0.05, 0.008, 0.004),
                ]
                rings = []
                for s_f, arch_z, hw, ht in secs:
                    d_xy = blen * s_f * math.cos(el)
                    d_z = blen * s_f * math.sin(el) + blen * arch_z
                    px = cx + ca * d_xy
                    py = cy + sa * d_xy
                    pz = cz + d_z
                    v_l = bm.verts.new((px - tx * hw, py - ty * hw, pz + ht * 0.6))
                    v_m = bm.verts.new((px, py, pz - ht))
                    v_r = bm.verts.new((px + tx * hw, py + ty * hw, pz + ht * 0.6))
                    rings.append((v_l, v_m, v_r))
                for i in range(len(rings) - 1):
                    r0, r1 = rings[i], rings[i + 1]
                    for f_verts in ([r0[0], r0[1], r1[1], r1[0]], [r0[1], r0[2], r1[2], r1[1]]):
                        f = bm.faces.new(f_verts)
                        f.smooth = True

    _apply_box_uvs(bm, 1.2)
    bm.to_mesh(mesh)
    bm.free()
    obj.data.materials.append(mat_leaf)
    return obj


def add_garden_palm(
    name: str,
    base_loc: tuple,
    mat_bark: bpy.types.Material,
    mat_frond: bpy.types.Material,
    height: float = 3.2,
    seed: int = 313,
    parent: bpy.types.Object | None = None,
) -> bpy.types.Object:
    """Graceful multi-stem Harare garden palm / cycad cluster (matches SBM entry garden!)."""
    rng = random.Random(seed)
    root = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(root)
    root.location = base_loc
    if parent is not None:
        root.parent = parent

    bm_t = bmesh.new()
    bm_f = bmesh.new()
    uv_f = bm_f.loops.layers.uv.verify()

    for si in range(3):
        az_s = (si / 3.0) * math.tau + rng.uniform(-0.3, 0.3)
        sh = height * rng.uniform(0.65, 1.05)
        lean = rng.uniform(0.18, 0.42)
        p0 = Vector((math.cos(az_s) * 0.14, math.sin(az_s) * 0.14, -0.02))
        p1 = Vector((math.cos(az_s) * (0.14 + lean * 0.55), math.sin(az_s) * (0.14 + lean * 0.55), sh * 0.52))
        p2 = Vector((math.cos(az_s) * (0.14 + lean), math.sin(az_s) * (0.14 + lean), sh))
        _bm_add_tapered_limb(bm_t, [p0, p1, p2], [0.09, 0.068, 0.048], segments=6)

        # Arching palm fronds radiating from crown p2
        for fi in range(7):
            fa = (fi / 7.0) * math.tau + rng.uniform(-0.22, 0.22)
            flen = rng.uniform(1.15, 1.65)
            fw = rng.uniform(0.42, 0.60)
            ca, sa = math.cos(fa), math.sin(fa)
            tx, ty = -sa, ca
            # 3-segment arching frond ribbon (double-sided leaf card)
            pts_f = [
                (0.0, 0.02, 0.25),
                (0.40, 0.28, 1.0),
                (0.78, 0.18, 0.85),
                (1.00, -0.22, 0.15),
            ]
            f_rows = []
            for sf, z_off, wf in pts_f:
                c_pt = p2 + Vector((ca * flen * sf, sa * flen * sf, z_off * flen * 0.55))
                hw = fw * 0.5 * wf
                v0 = bm_f.verts.new(c_pt - Vector((tx * hw, ty * hw, 0.0)))
                v1 = bm_f.verts.new(c_pt + Vector((tx * hw, ty * hw, 0.0)))
                f_rows.append((v0, v1, sf))
            for i in range(len(f_rows) - 1):
                r0, r1 = f_rows[i], f_rows[i + 1]
                face = bm_f.faces.new([r0[0], r0[1], r1[1], r1[0]])
                face.smooth = True
                for loop, uv in zip(face.loops, [(0.0, r0[2]), (1.0, r0[2]), (1.0, r1[2]), (0.0, r1[2])]):
                    loop[uv_f].uv = uv

    m_t = bpy.data.meshes.new(f"{name}_Stems")
    bm_t.to_mesh(m_t)
    bm_t.free()
    o_t = bpy.data.objects.new(f"{name}_Stems", m_t)
    bpy.context.collection.objects.link(o_t)
    o_t.data.materials.append(mat_bark)
    o_t.parent = root

    m_f = bpy.data.meshes.new(f"{name}_Fronds")
    bm_f.to_mesh(m_f)
    bm_f.free()
    o_f = bpy.data.objects.new(f"{name}_Fronds", m_f)
    bpy.context.collection.objects.link(o_f)
    o_f.data.materials.append(mat_frond)
    o_f.parent = root
    return root


def add_stretch_marquee(
    name: str,
    loc: tuple,
    size_x: float,
    size_y: float,
    eave_z: float,
    peak_z: float,
    mat_canvas: bpy.types.Material,
    mat_pole: bpy.types.Material,
    peaks: list[tuple] | None = None,
    parent: bpy.types.Object | None = None,
) -> bpy.types.Object:
    """Sculpted white peaked stretch marquee tent (signature Queen of Hearts 1 Hurworth Rd architecture!)."""
    root = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(root)
    root.location = loc
    if parent is not None:
        root.parent = parent

    hx, hy = size_x * 0.5, size_y * 0.5
    if peaks is None:
        peaks = [(-size_x * 0.22, 0.0, peak_z), (size_x * 0.22, 0.0, peak_z)]

    nx, ny = 16, 12
    mesh = bpy.data.meshes.new(f"{name}_Membrane")
    obj = bpy.data.objects.new(f"{name}_Membrane", mesh)
    bpy.context.collection.objects.link(obj)
    obj.parent = root
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.verify()

    grid = []
    for iy in range(ny + 1):
        vy_t = iy / ny
        y = -hy + vy_t * size_y
        row = []
        for ix in range(nx + 1):
            vx_t = ix / nx
            x = -hx + vx_t * size_x
            # Tensioned Gaussian-cone peak heights + catenary scalloped edge sag
            h_lift = 0.0
            for px, py, pz in peaks:
                d = math.hypot((x - px) / (size_x * 0.34), (y - py) / (size_y * 0.42))
                h_lift = max(h_lift, (pz - eave_z) * math.exp(-d * 1.65))
            # Edge scalloping between corner/mid poles
            edge_dist = min(vx_t, 1.0 - vx_t, vy_t, 1.0 - vy_t)
            scallop = (1.0 - min(edge_dist / 0.22, 1.0)) * 0.28 * (
                math.sin(vx_t * math.pi * 2.0) ** 2 + math.sin(vy_t * math.pi) ** 2
            )
            z = eave_z + h_lift + scallop * 0.35
            row.append(bm.verts.new((x, y, z)))
        grid.append(row)

    for iy in range(ny):
        for ix in range(nx):
            f = bm.faces.new([grid[iy][ix], grid[iy][ix + 1], grid[iy + 1][ix + 1], grid[iy + 1][ix]])
            f.smooth = True
            for loop in f.loops:
                co = loop.vert.co
                loop[uv_layer].uv = ((co.x / size_x) + 0.5, (co.y / size_y) + 0.5)

    bm.to_mesh(mesh)
    bm.free()
    obj.data.materials.append(mat_canvas)

    # Perimeter galvanized tension poles + internal peak king-poles
    pole_pts = [
        (-hx, -hy, eave_z), (0.0, -hy, eave_z + 0.12), (hx, -hy, eave_z),
        (-hx, hy, eave_z), (0.0, hy, eave_z + 0.12), (hx, hy, eave_z),
    ]
    for pi, (px, py, ph) in enumerate(pole_pts):
        add_cylinder(f"{name}_Pole_{pi}", (px, py, ph * 0.5), 0.036, ph, mat_pole, segments=8, parent=root)
    for ki, (px, py, pz) in enumerate(peaks):
        add_cylinder(f"{name}_KingPole_{ki}", (px, py, pz * 0.5), 0.048, pz, mat_pole, segments=8, parent=root)
    return root


def add_market_umbrella(
    name: str,
    loc: tuple,
    mat_canopy: bpy.types.Material,
    mat_pole: bpy.types.Material,
    mat_base: bpy.types.Material,
    radius: float = 1.45,
    height: float = 2.55,
    sides: int = 8,
    yaw: float = 0.0,
    parent: bpy.types.Object | None = None,
) -> bpy.types.Object:
    """Crisp Harare garden café market umbrella (sloped canopy, valance skirt, pole & weighted stone base)."""
    root = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(root)
    root.location = loc
    root.rotation_euler = (0.0, 0.0, yaw)
    if parent is not None:
        root.parent = parent

    # Weighted octagonal concrete/stone base + pole
    add_cylinder(f"{name}_Base", (0.0, 0.0, 0.055), 0.28, 0.11, mat_base, radius2=0.24, segments=8, parent=root)
    add_cylinder(f"{name}_Pole", (0.0, 0.0, height * 0.5), 0.026, height, mat_pole, segments=8, parent=root)

    # Sculpted umbrella canopy with subtle fabric droop between ribs & hanging skirt valance
    mesh = bpy.data.meshes.new(f"{name}_Canopy")
    obj = bpy.data.objects.new(f"{name}_Canopy", mesh)
    bpy.context.collection.objects.link(obj)
    obj.parent = root
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.verify()

    eave_z = height - 0.34
    skirt_z = eave_z - 0.14
    apex = bm.verts.new((0.0, 0.0, height + 0.05))
    mid_ring = []
    rim_ring = []
    skirt_ring = []
    # Double resolution around rim so fabric sags slightly between the 8 tension ribs!
    n_pts = sides * 2
    for i in range(n_pts):
        a = (i / n_pts) * math.tau + math.pi / sides
        is_rib = (i % 2 == 0)
        sag_mid = 0.0 if is_rib else -0.022
        sag_rim = 0.0 if is_rib else -0.018
        r_fac = 1.0 if is_rib else 0.965
        ca, sa = math.cos(a), math.sin(a)
        mid_ring.append(bm.verts.new((ca * radius * 0.55 * r_fac, sa * radius * 0.55 * r_fac, eave_z + 0.24 + sag_mid)))
        rim_ring.append(bm.verts.new((ca * radius * r_fac, sa * radius * r_fac, eave_z + sag_rim)))
        skirt_ring.append(bm.verts.new((ca * radius * r_fac * 1.01, sa * radius * r_fac * 1.01, skirt_z + sag_rim * 0.7)))
    for i in range(n_pts):
        ni = (i + 1) % n_pts
        f1 = bm.faces.new([apex, mid_ring[i], mid_ring[ni]])
        f2 = bm.faces.new([mid_ring[i], rim_ring[i], rim_ring[ni], mid_ring[ni]])
        f3 = bm.faces.new([rim_ring[i], skirt_ring[i], skirt_ring[ni], rim_ring[ni]])
        for f in (f1, f2, f3):
            f.smooth = True
            for loop in f.loops:
                co = loop.vert.co
                loop[uv_layer].uv = (co.x / (radius * 1.1) + 0.5, co.y / (radius * 1.1) + 0.5)
    bm.to_mesh(mesh)
    bm.free()
    obj.data.materials.append(mat_canopy)

    # Underside radial structural ribs (batched into 1 clean mesh)
    bm_ribs = bmesh.new()
    for i in range(sides):
        a = (i / sides) * math.tau + math.pi / sides
        p_rib = Vector((math.cos(a) * radius * 0.96, math.sin(a) * radius * 0.96, eave_z - 0.01))
        p_hub = Vector((0.0, 0.0, height - 0.02))
        _bm_add_tapered_limb(bm_ribs, [p_hub, p_rib], [0.012, 0.008], segments=4)
    m_ribs = bpy.data.meshes.new(f"{name}_Ribs")
    bm_ribs.to_mesh(m_ribs)
    bm_ribs.free()
    o_ribs = bpy.data.objects.new(f"{name}_Ribs", m_ribs)
    bpy.context.collection.objects.link(o_ribs)
    o_ribs.data.materials.append(mat_pole)
    o_ribs.parent = root

    # Finial cap
    add_cylinder(f"{name}_Finial", (0.0, 0.0, height + 0.08), 0.035, 0.08, mat_pole, radius2=0.015, segments=8, parent=root)
    return root


def add_organic_boxwood_hedge_ring(
    name: str,
    center: tuple,
    r_major: float,
    half_width: float,
    height: float,
    mat_core: bpy.types.Material,
    mat_leaf_card: bpy.types.Material,
    n_cards: int = 340,
    seed: int = 404,
    parent: bpy.types.Object | None = None,
) -> bpy.types.Object:
    """Lush organic circular boxwood hedge: recessed dark leafy inner core + hundreds of varied-angle fine leaf cards!"""
    root = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(root)
    if parent is not None:
        root.parent = parent

    cx, cy, cz = center
    rng = random.Random(seed)

    # 1. Recessed dark inner leafy core (smaller than outer silhouette so cards form the ragged outer edge!)
    core_mesh = bpy.data.meshes.new(f"{name}_Core")
    core_obj = bpy.data.objects.new(f"{name}_Core", core_mesh)
    bpy.context.collection.objects.link(core_obj)
    core_obj.parent = root
    bm_h = bmesh.new()
    n_ring = 28
    cw = half_width * 0.72
    ch = height * 0.84
    prof = [
        (-cw, 0.02), (-cw * 1.02, ch * 0.55), (-cw * 0.82, ch * 0.92),
        (0.0, ch), (cw * 0.82, ch * 0.92), (cw * 1.02, ch * 0.55), (cw, 0.02),
    ]
    n_prof = len(prof)
    ring_loops = []
    for ir in range(n_ring):
        ang = (ir / n_ring) * math.tau
        ca, sa = math.cos(ang), math.sin(ang)
        loop_v = []
        for dr_p, dz_p in prof:
            rr = r_major + dr_p + rng.uniform(-0.025, 0.025)
            zz = cz + dz_p + (rng.uniform(-0.02, 0.02) if dz_p > 0.1 else 0.0)
            loop_v.append(bm_h.verts.new((cx + ca * rr, cy + sa * rr, zz)))
        ring_loops.append(loop_v)
    for ir in range(n_ring):
        nir = (ir + 1) % n_ring
        for ip in range(n_prof):
            nip = (ip + 1) % n_prof
            f = bm_h.faces.new([ring_loops[ir][ip], ring_loops[nir][ip], ring_loops[nir][nip], ring_loops[ir][nip]])
            f.smooth = True
    _apply_box_uvs(bm_h, 1.4)
    bm_h.to_mesh(core_mesh)
    bm_h.free()
    core_obj.data.materials.append(mat_core)

    # 2. Hundreds of varied-angle fine boxwood leaf cards forming an authentic organic clipped-foliage cloud!
    cards_mesh = bpy.data.meshes.new(f"{name}_LeafCards")
    cards_obj = bpy.data.objects.new(f"{name}_LeafCards", cards_mesh)
    bpy.context.collection.objects.link(cards_obj)
    cards_obj.parent = root
    bm_c = bmesh.new()
    uv_layer = bm_c.loops.layers.uv.verify()

    for ci in range(n_cards):
        ang = (ci / n_cards) * math.tau + rng.uniform(-0.08, 0.08)
        ca, sa = math.cos(ang), math.sin(ang)
        # Distribute across outer side (45%), top crown (35%), and inner side (20%)
        zone = rng.random()
        if zone < 0.45:
            dr = rng.uniform(half_width * 0.45, half_width * 1.15)
            dz = rng.uniform(0.10, height * 0.96)
            pitch = rng.uniform(-0.45, 0.45)
        elif zone < 0.80:
            dr = rng.uniform(-half_width * 0.85, half_width * 0.95)
            dz = rng.uniform(height * 0.72, height * 1.08)
            pitch = rng.uniform(0.55, 1.35)  # mostly horizontal/tilted leafy top!
        else:
            dr = rng.uniform(-half_width * 1.08, -half_width * 0.40)
            dz = rng.uniform(0.12, height * 0.94)
            pitch = rng.uniform(-0.45, 0.45)

        rr = r_major + dr
        c_pt = Vector((cx + ca * rr, cy + sa * rr, cz + dz))
        hw = rng.uniform(0.14, 0.25)
        hh = rng.uniform(0.13, 0.23)
        rot_e = Euler((pitch, rng.uniform(-0.55, 0.55), ang + rng.uniform(-0.8, 0.8)))
        rm = rot_e.to_matrix()
        corners = [Vector((-hw, 0, -hh)), Vector((hw, 0, -hh)), Vector((hw, 0, hh)), Vector((-hw, 0, hh))]
        verts = [bm_c.verts.new(c_pt + rm @ v) for v in corners]
        face = bm_c.faces.new(verts)
        for loop, uv in zip(face.loops, [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]):
            loop[uv_layer].uv = uv

    bm_c.to_mesh(cards_mesh)
    bm_c.free()
    cards_obj.data.materials.append(mat_leaf_card)
    return root


def add_topiary_urn(
    name: str,
    loc: tuple,
    mat_stone: bpy.types.Material,
    mat_boxwood: bpy.types.Material,
    scale: float = 1.0,
    mat_leaf_card: bpy.types.Material | None = None,
    parent: bpy.types.Object | None = None,
) -> bpy.types.Object:
    """Classical fluted stone garden urn with organic leafy clipped boxwood topiary (from Queen of Hearts photo!)."""
    root = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(root)
    root.location = loc
    if parent is not None:
        root.parent = parent

    s = scale
    add_box(f"{name}_Plinth", (0.0, 0.0, 0.07 * s), (0.44 * s, 0.44 * s, 0.14 * s), mat_stone, bevel=0.015 * s, parent=root)
    add_cylinder(f"{name}_Foot", (0.0, 0.0, 0.21 * s), 0.18 * s, 0.16 * s, mat_stone, radius2=0.11 * s, segments=12, parent=root)
    add_cylinder(f"{name}_Bowl", (0.0, 0.0, 0.44 * s), 0.13 * s, 0.34 * s, mat_stone, radius2=0.28 * s, segments=14, parent=root)
    add_cylinder(f"{name}_Rim", (0.0, 0.0, 0.63 * s), 0.31 * s, 0.06 * s, mat_stone, radius2=0.32 * s, segments=14, parent=root)

    # Organic inner core + outward-splayed fine boxwood leaf cards so silhouette is genuinely leafy!
    core_rad = (0.26 if mat_leaf_card is not None else 0.33) * s
    mesh = bpy.data.meshes.new(f"{name}_Topiary")
    obj = bpy.data.objects.new(f"{name}_Topiary", mesh)
    bpy.context.collection.objects.link(obj)
    obj.parent = root
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=core_rad)
    rng = random.Random(abs(hash(name)) % 10000)
    for v in bm.verts:
        v.co *= rng.uniform(0.92, 1.08)
        v.co.z *= 0.94
        v.co.z += 0.90 * s
    _apply_box_uvs(bm, 1.6)
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons:
        p.use_smooth = True
    obj.data.materials.append(mat_boxwood)

    if mat_leaf_card is not None:
        cmesh = bpy.data.meshes.new(f"{name}_TopiaryLeaves")
        cobj = bpy.data.objects.new(f"{name}_TopiaryLeaves", cmesh)
        bpy.context.collection.objects.link(cobj)
        cobj.parent = root
        bmc = bmesh.new()
        uv_l = bmc.loops.layers.uv.verify()
        center_t = Vector((0.0, 0.0, 0.90 * s))
        for _ in range(42):
            # Uniform direction on sphere
            u = rng.uniform(-0.85, 1.0)
            th = rng.uniform(0, math.tau)
            r_xy = math.sqrt(max(0.0, 1.0 - u * u))
            n_dir = Vector((r_xy * math.cos(th), r_xy * math.sin(th), u * 0.94))
            pt = center_t + n_dir * (0.29 * s * rng.uniform(0.86, 1.12))
            hw = 0.135 * s * rng.uniform(0.82, 1.20)
            hh = 0.135 * s * rng.uniform(0.82, 1.20)
            rm = Euler((rng.uniform(-1.2, 1.2), rng.uniform(-1.2, 1.2), rng.uniform(0, math.tau))).to_matrix()
            corners = [Vector((-hw, 0, -hh)), Vector((hw, 0, -hh)), Vector((hw, 0, hh)), Vector((-hw, 0, hh))]
            verts = [bmc.verts.new(pt + rm @ v) for v in corners]
            face = bmc.faces.new(verts)
            for loop, uv in zip(face.loops, [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]):
                loop[uv_l].uv = uv
        bmc.to_mesh(cmesh)
        bmc.free()
        cobj.data.materials.append(mat_leaf_card)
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
    n_bulbs: int = 10,
    parent: bpy.types.Object | None = None,
) -> bpy.types.Object:
    """Batched catenary festoon cable + weatherproof drop sockets + glowing warm 2200K Edison bulbs."""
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

    # Merged cable mesh
    pts = [_pt(i / n_segments) for i in range(n_segments + 1)]
    mesh_c = bpy.data.meshes.new(f"{name}_Cable")
    obj_c = bpy.data.objects.new(f"{name}_Cable", mesh_c)
    bpy.context.collection.objects.link(obj_c)
    obj_c.parent = root
    bm_c = bmesh.new()
    _bm_add_tapered_limb(bm_c, pts, [0.011] * len(pts), segments=5, uv_v_scale=1.0)
    bm_c.to_mesh(mesh_c)
    bm_c.free()
    obj_c.data.materials.append(cable_mat)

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
        # Compact drop socket collar (4-sided cylinder — indistinguishable at 4.5m height!)
        mat_s = Matrix.Translation((bp.x, bp.y, bp.z - 0.065))
        bmesh.ops.create_cone(bm_s, cap_ends=True, segments=4, radius1=0.018, radius2=0.012, depth=0.11, matrix=mat_s)
        # Compact smooth teardrop Edison filament bulb (8-face smooth octahedron/bipyramid scaled to teardrop)
        mat_b = Matrix.Translation((bp.x, bp.y, bp.z - 0.155)) @ Matrix.Diagonal((0.042, 0.042, 0.056, 1.0))
        bmesh.ops.create_cone(bm_b, cap_ends=True, segments=6, radius1=0.75, radius2=1.0, depth=0.95, matrix=mat_b)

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


# ---------------------------------------------------------------------------
# GLB Export (strict <= 2.2 MB) & Photorealistic 1280x720 Cycles AgX Preview
# ---------------------------------------------------------------------------

def _join_meshes_by_material() -> None:
    """Merge single-material static meshes into one clean mesh per material to cut glTF overhead ~40% with 0% visual change."""
    bpy.context.view_layer.update()
    groups: dict[str, list[bpy.types.Object]] = {}
    for obj in list(bpy.data.objects):
        if obj.type != "MESH" or obj.data is None:
            continue
        if len(obj.data.materials) != 1 or obj.data.materials[0] is None:
            continue
        mname = obj.data.materials[0].name
        groups.setdefault(mname, []).append(obj)

    for mname, objs in groups.items():
        if len(objs) < 2:
            continue
        mat = objs[0].data.materials[0]
        bm = bmesh.new()
        for o in objs:
            me = o.data
            if len(me.polygons) == 0:
                continue
            bm_sub = bmesh.new()
            bm_sub.from_mesh(me)
            bmesh.ops.transform(bm_sub, matrix=o.matrix_world, verts=bm_sub.verts)
            tmp_m = bpy.data.meshes.new("_merge_tmp")
            bm_sub.to_mesh(tmp_m)
            bm_sub.free()
            bm.from_mesh(tmp_m)
            bpy.data.meshes.remove(tmp_m)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
        new_mesh = bpy.data.meshes.new(f"Merged_{mname}")
        bm.to_mesh(new_mesh)
        bm.free()
        new_mesh.materials.append(mat)
        new_obj = bpy.data.objects.new(f"Merged_{mname}", new_mesh)
        bpy.context.collection.objects.link(new_obj)
        for o in objs:
            old_me = o.data
            bpy.data.objects.remove(o, do_unlink=True)
            if old_me and old_me.users == 0:
                bpy.data.meshes.remove(old_me)


def export_glb(out_path: str) -> dict:
    """Export current scene (meshes only, no cameras/lights) as compact GLB strictly <= 2.4 MB."""
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    for obj in list(bpy.data.objects):
        if obj.type in {"CAMERA", "LIGHT"}:
            bpy.data.objects.remove(obj, do_unlink=True)

    _join_meshes_by_material()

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
        export_jpeg_quality=64,
        export_yup=True,
        export_apply=True,
        export_lights=False,
        export_cameras=False,
    )
    size_bytes = os.path.getsize(out_path)
    size_mb = size_bytes / (1024.0 * 1024.0)
    print(f"[EXPORT] {out_path} -> {size_mb:.3f} MB ({size_bytes} bytes), {meshes} meshes, {tris} tris")
    if size_bytes > MAX_GLB_BYTES:
        raise RuntimeError(f"GLB exceeds strict {MAX_GLB_BYTES / (1024*1024):.1f} MB limit: {size_mb:.3f} MB ({out_path})")
    return {"path": out_path, "bytes": size_bytes, "mb": round(size_mb, 3), "meshes": meshes, "tris": tris}


def enhance_materials_for_cycles_agx(ao_distance: float = 0.72, ao_strength: float = 0.62) -> None:
    """Cycles-only photorealism pass (call ONLY AFTER export_glb!): injects real Cycles Ambient Occlusion crevice
    darkening into opaque architectural materials so corners, mortar joints, and eaves look photographic!"""
    for mat in bpy.data.materials:
        if not mat.use_nodes or mat.node_tree is None:
            continue
        nt = mat.node_tree
        nodes = nt.nodes
        links = nt.links
        bsdf = next((n for n in nodes if n.type == "BSDF_PRINCIPLED"), None)
        if bsdf is None:
            continue
        # Skip transparent glass, alpha-cutout foliage, and emissive bulbs/signs
        alpha_in = bsdf.inputs.get("Alpha")
        if alpha_in and (alpha_in.is_linked or alpha_in.default_value < 0.95):
            continue
        em_str = bsdf.inputs.get("Emission Strength")
        if em_str and em_str.default_value > 0.05:
            continue
        if any(n.type == "AMBIENT_OCCLUSION" for n in nodes):
            continue

        bc_in = bsdf.inputs["Base Color"]
        ao = nodes.new("ShaderNodeAmbientOcclusion")
        ao.samples = 16
        ao.inputs["Distance"].default_value = ao_distance

        mr = nodes.new("ShaderNodeMapRange")
        mr.clamp = True
        mr.inputs["From Min"].default_value = 0.05
        mr.inputs["From Max"].default_value = 0.92
        mr.inputs["To Min"].default_value = max(0.28, 1.0 - ao_strength)
        mr.inputs["To Max"].default_value = 1.0
        links.new(ao.outputs["AO"], mr.inputs["Value"])

        mix = nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.clamp_result = True
        mix.inputs["Factor"].default_value = 1.0

        if bc_in.is_linked:
            src_sock = bc_in.links[0].from_socket
            links.remove(bc_in.links[0])
            links.new(src_sock, mix.inputs[6])  # Color A
        else:
            mix.inputs[6].default_value = tuple(bc_in.default_value)
        links.new(mr.outputs["Result"], mix.inputs[7])  # Color B (scalar broadcast to greyscale)
        links.new(mix.outputs[2], bc_in)  # Result -> Base Color


def render_cycles_agx_preview(
    out_png: str,
    cam_loc: tuple,
    target_loc: tuple,
    lens: float = 32.0,
    night_mode: bool = False,
    samples: int = 56,
    res_x: int = 1280,
    res_y: int = 720,
    exposure: float | None = None,
    sun_elevation_deg: float = 17.0,
    sun_rotation_deg: float = 128.0,
    hdri_path: str | None = None,
    hdri_rotation_deg: float = 0.0,
    hdri_strength: float = 1.0,
    sun_energy: float = 0.0,
    sun_angle_deg: float = 1.1,
    sun_color: tuple = (1.0, 0.95, 0.88),
    dof_fstop: float | None = None,
    dof_focus_dist: float | None = None,
    enable_glare: bool = True,
    glare_threshold: float = 1.1,
    glare_mix: float = -0.25,
    glare_size: int = 8,
    extra_lights: list[dict] | None = None,
) -> None:
    """Render 1280x720 Cycles AgX denoised preview PNG using real Southern African HDRI, Compositor Fog Glow & DoF."""
    os.makedirs(os.path.dirname(out_png), exist_ok=True)
    enhance_materials_for_cycles_agx(ao_distance=0.75, ao_strength=0.60 if night_mode else 0.56)

    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.render.threads_mode = "FIXED"
    scene.render.threads = 2
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 8
    scene.cycles.diffuse_bounces = 4
    scene.cycles.glossy_bounces = 4
    scene.cycles.transmission_bounces = 6
    scene.cycles.transparent_max_bounces = 12
    scene.render.resolution_x = res_x
    scene.render.resolution_y = res_y
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"

    scene.view_settings.view_transform = "AgX"
    try:
        scene.view_settings.look = "AgX - Medium High Contrast"
    except Exception:
        pass
    if exposure is not None:
        scene.view_settings.exposure = exposure
    else:
        scene.view_settings.exposure = 0.35 if night_mode else -0.35

    world = bpy.data.worlds.new("PreviewWorldV3")
    scene.world = world
    world.use_nodes = True
    nt = world.node_tree
    nodes = nt.nodes
    links = nt.links
    bg = nodes.get("Background")

    if hdri_path and os.path.exists(hdri_path):
        tc = nodes.new("ShaderNodeTexCoord")
        mp = nodes.new("ShaderNodeMapping")
        mp.inputs["Rotation"].default_value = (0.0, 0.0, math.radians(hdri_rotation_deg))
        env = nodes.new("ShaderNodeTexEnvironment")
        env_img = bpy.data.images.load(hdri_path, check_existing=True)
        env.image = env_img
        links.new(tc.outputs["Generated"], mp.inputs["Vector"])
        links.new(mp.outputs["Vector"], env.inputs["Vector"])
        links.new(env.outputs["Color"], bg.inputs["Color"])
        bg.inputs["Strength"].default_value = hdri_strength
    elif night_mode:
        tc = nodes.new("ShaderNodeTexCoord")
        sep = nodes.new("ShaderNodeSeparateXYZ")
        ramp = nodes.new("ShaderNodeValToRGB")
        cr = ramp.color_ramp
        cr.interpolation = "B_SPLINE"
        cr.elements[0].position = 0.0
        cr.elements[0].color = (0.48, 0.19, 0.06, 1.0)
        cr.elements[1].position = 0.52
        cr.elements[1].color = (0.014, 0.024, 0.072, 1.0)
        e_low = cr.elements.new(0.045)
        e_low.color = (0.58, 0.24, 0.09, 1.0)
        e_mid = cr.elements.new(0.14)
        e_mid.color = (0.20, 0.09, 0.16, 1.0)
        e_hi = cr.elements.new(0.28)
        e_hi.color = (0.045, 0.045, 0.115, 1.0)
        links.new(tc.outputs["Generated"], sep.inputs["Vector"])
        mr = nodes.new("ShaderNodeMapRange")
        mr.clamp = True
        mr.inputs["From Min"].default_value = -0.02
        mr.inputs["From Max"].default_value = 0.65
        mr.inputs["To Min"].default_value = 0.0
        mr.inputs["To Max"].default_value = 1.0
        links.new(sep.outputs["Z"], mr.inputs["Value"])
        links.new(mr.outputs["Result"], ramp.inputs["Fac"])
        links.new(ramp.outputs["Color"], bg.inputs["Color"])
        bg.inputs["Strength"].default_value = 1.15
    else:
        sky = nodes.new("ShaderNodeTexSky")
        sky.sky_type = "NISHITA"
        sky.sun_elevation = math.radians(sun_elevation_deg)
        sky.sun_rotation = math.radians(sun_rotation_deg)
        sky.altitude = 1490.0
        sky.air_density = 1.15
        sky.dust_density = 1.35
        links.new(sky.outputs["Color"], bg.inputs["Color"])
        bg.inputs["Strength"].default_value = 0.62

    # Optional crisp Harare Highveld directional Sun lamp synced to HDRI lighting
    if sun_energy > 0.0:
        sd = bpy.data.lights.new("HarareHighveldSun", type="SUN")
        sd.energy = sun_energy
        sd.color = sun_color
        sd.angle = math.radians(sun_angle_deg)
        so = bpy.data.objects.new("HarareHighveldSun", sd)
        bpy.context.collection.objects.link(so)
        so.rotation_euler = (
            math.radians(90.0 - sun_elevation_deg),
            0.0,
            math.radians(sun_rotation_deg),
        )

    if extra_lights:
        for idx, cfg in enumerate(extra_lights):
            ltype = cfg.get("type", "POINT")
            ld = bpy.data.lights.new(f"PrevLight_{idx}", type=ltype)
            ld.energy = cfg.get("energy", 350.0)
            ld.color = cfg.get("color", (1.0, 0.78, 0.45))
            if ltype == "AREA":
                ld.size = cfg.get("size", 1.2)
            elif hasattr(ld, "shadow_soft_size"):
                ld.shadow_soft_size = cfg.get("radius", 0.35)
            if ltype == "SPOT":
                ld.spot_size = math.radians(cfg.get("spot_deg", 65.0))
                ld.spot_blend = cfg.get("spot_blend", 0.45)
            lo = bpy.data.objects.new(f"PrevLight_{idx}", ld)
            bpy.context.collection.objects.link(lo)
            lo.location = cfg["loc"]
            if "target" in cfg:
                d = Vector(cfg["target"]) - Vector(cfg["loc"])
                lo.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()

    # Compositor: Cinematic Fog Glow bloom for 2200K Edison bokeh & sunlit specular polish
    if enable_glare:
        scene.use_nodes = True
        cnt = scene.node_tree
        cnt.nodes.clear()
        rl = cnt.nodes.new("CompositorNodeRLayers")
        glare = cnt.nodes.new("CompositorNodeGlare")
        glare.glare_type = "FOG_GLOW"
        glare.quality = "HIGH"
        glare.threshold = glare_threshold
        glare.mix = glare_mix
        glare.size = glare_size
        comp = cnt.nodes.new("CompositorNodeComposite")
        cnt.links.new(rl.outputs["Image"], glare.inputs["Image"])
        cnt.links.new(glare.outputs["Image"], comp.inputs["Image"])

    cam_d = bpy.data.cameras.new("PreviewCam")
    cam_d.lens = lens
    cam_d.clip_end = 500.0
    if dof_fstop is not None:
        cam_d.dof.use_dof = True
        cam_d.dof.aperture_fstop = dof_fstop
        cam_d.dof.aperture_blades = 7
        cam_d.dof.focus_distance = (
            dof_focus_dist if dof_focus_dist is not None else (Vector(target_loc) - Vector(cam_loc)).length
        )
    cam_o = bpy.data.objects.new("PreviewCam", cam_d)
    bpy.context.collection.objects.link(cam_o)
    cam_o.location = cam_loc
    direction = Vector(target_loc) - Vector(cam_loc)
    cam_o.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam_o

    scene.render.filepath = out_png
    bpy.ops.render.render(write_still=True)
    print(f"[PREVIEW] Rendered {out_png} ({res_x}x{res_y}, {samples} samples)")
