"""
LOC-09 (ZoneRoot_Borrowdale) — Shared Blender 4.3 PBR & Geometry Utility Library
Harare, Zimbabwe | Godot 4.3 Forward+ GLB Pipeline (strictly <= 2.5 MB per GLB)
"""

import math
import os
import random
import tempfile
import bmesh
import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector

REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
PBR_ROOT = os.path.join(REPO_ROOT, "assets", "textures", "pbr")
TMP_TEX_DIR = os.path.join(tempfile.gettempdir(), "loc09_borrowdale_tex")
os.makedirs(TMP_TEX_DIR, exist_ok=True)


# -----------------------------------------------------------------------------
# Scene & Mesh Utilities
# -----------------------------------------------------------------------------

def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0


def ensure_collection(name: str, parent=None):
    if name in bpy.data.collections:
        return bpy.data.collections[name]
    col = bpy.data.collections.new(name)
    if parent is None:
        bpy.context.scene.collection.children.link(col)
    else:
        parent.children.link(col)
    return col


def link_obj(obj, col=None):
    target = col if col is not None else bpy.context.scene.collection
    if obj.name not in target.objects:
        target.objects.link(obj)
    return obj


def apply_box_uv(mesh: bpy.types.Mesh, scale: float = 0.5) -> None:
    """Fast tri-planar world/local box UV projection for architectural meshes."""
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


def apply_planar_uv(mesh: bpy.types.Mesh, axis: str = "Y") -> None:
    """Normalized [0, 1] planar UV mapping for signs, screens, and panels."""
    bm = bmesh.new()
    bm.from_mesh(mesh)
    uv_layer = bm.loops.layers.uv.verify()
    xs = [v.co.x for v in bm.verts] or [0.0]
    ys = [v.co.y for v in bm.verts] or [0.0]
    zs = [v.co.z for v in bm.verts] or [0.0]
    min_x, max_x = min(xs), max(xs)
    min_y, max_y = min(ys), max(ys)
    min_z, max_z = min(zs), max(zs)
    dx = max(max_x - min_x, 1e-5)
    dy = max(max_y - min_y, 1e-5)
    dz = max(max_z - min_z, 1e-5)
    for face in bm.faces:
        for loop in face.loops:
            co = loop.vert.co
            if axis == "Y":
                u = (co.x - min_x) / dx
                v = (co.z - min_z) / dz
            elif axis == "X":
                u = (co.y - min_y) / dy
                v = (co.z - min_z) / dz
            else:
                u = (co.x - min_x) / dx
                v = (co.y - min_y) / dy
            loop[uv_layer].uv = (u, v)
    bm.to_mesh(mesh)
    bm.free()


def add_mesh_object(name: str, bm: bmesh.types.BMesh, mat=None, col=None,
                    uv_scale: float = 0.5, smooth: bool = False,
                    planar_uv_axis: str = "") -> bpy.types.Object:
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    if planar_uv_axis:
        apply_planar_uv(mesh, planar_uv_axis)
    elif not mesh.uv_layers:
        apply_box_uv(mesh, uv_scale)
    if smooth:
        for poly in mesh.polygons:
            poly.use_smooth = True
    obj = bpy.data.objects.new(name, mesh)
    if mat is not None:
        obj.data.materials.append(mat)
    link_obj(obj, col)
    return obj


def add_box(name: str, center, size, mat=None, col=None,
            bevel: float = 0.0, bevel_segs: int = 1,
            rot_euler=(0.0, 0.0, 0.0), uv_scale: float = 0.5,
            planar_uv_axis: str = "") -> bpy.types.Object:
    bm = bmesh.new()
    sx, sy, sz = size
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=(sx, sy, sz), verts=bm.verts)
    if bevel > 0.0:
        max_b = min(sx, sy, sz) * 0.42
        bmesh.ops.bevel(
            bm,
            geom=list(bm.edges),
            offset=min(bevel, max_b),
            segments=bevel_segs,
            profile=0.5,
            affect="EDGES",
            clamp_overlap=True,
        )
    obj = add_mesh_object(
        name, bm, mat=mat, col=col, uv_scale=uv_scale,
        smooth=(bevel > 0.0 and bevel_segs >= 2),
        planar_uv_axis=planar_uv_axis,
    )
    obj.location = Vector(center)
    obj.rotation_euler = Euler(rot_euler, "XYZ")
    return obj


def add_cylinder(name: str, center, radius_bottom: float, radius_top: float,
                 depth: float, segments: int = 16, mat=None, col=None,
                 rot_euler=(0.0, 0.0, 0.0), uv_scale: float = 0.6,
                 smooth: bool = True) -> bpy.types.Object:
    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segments,
        radius1=radius_bottom,
        radius2=radius_top,
        depth=depth,
    )
    obj = add_mesh_object(name, bm, mat=mat, col=col, uv_scale=uv_scale, smooth=smooth)
    obj.location = Vector(center)
    obj.rotation_euler = Euler(rot_euler, "XYZ")
    return obj


def add_prism_roof(name: str, center, width: float, length: float, height: float,
                   mat=None, col=None, ridge_along: str = "X",
                   overhang: float = 0.35, uv_scale: float = 0.5) -> bpy.types.Object:
    """Create a pitched gable roof with clean underside soffit and eaves overhang."""
    bm = bmesh.new()
    hx = width * 0.5 + (overhang if ridge_along == "Y" else overhang * 0.6)
    hy = length * 0.5 + (overhang if ridge_along == "X" else overhang * 0.6)
    thick = 0.14
    if ridge_along == "X":
        # Ridge runs along X, slopes fall along +/-Y
        pts_l = [(-hx, -hy, 0.0), (-hx, hy, 0.0), (-hx, 0.0, height)]
        pts_r = [(hx, -hy, 0.0), (hx, hy, 0.0), (hx, 0.0, height)]
    else:
        # Ridge runs along Y, slopes fall along +/-X
        pts_l = [(-hx, -hy, 0.0), (hx, -hy, 0.0), (0.0, -hy, height)]
        pts_r = [(-hx, hy, 0.0), (hx, hy, 0.0), (0.0, hy, height)]

    vl = [bm.verts.new(p) for p in pts_l]
    vr = [bm.verts.new(p) for p in pts_r]
    bm.faces.new([vl[0], vl[1], vl[2]])
    bm.faces.new([vr[2], vr[1], vr[0]])
    bm.faces.new([vl[0], vr[0], vr[2], vl[2]])
    bm.faces.new([vl[2], vr[2], vr[1], vl[1]])
    bm.faces.new([vl[1], vr[1], vr[0], vl[0]])
    # Slight z lift so soffit meets wall top cleanly
    bmesh.ops.translate(bm, verts=bm.verts, vec=(0.0, 0.0, -thick * 0.3))
    obj = add_mesh_object(name, bm, mat=mat, col=col, uv_scale=uv_scale)
    obj.location = Vector(center)
    return obj


def add_cape_dutch_gable(name: str, center, width: float, height: float,
                         thickness: float = 0.38, mat=None, trim_mat=None,
                         col=None, rot_z: float = 0.0) -> list:
    """Signature Sam Levy's Village Cape-Dutch curved & stepped decorative gable."""
    objs = []
    bm = bmesh.new()
    hw = width * 0.5
    # Profile of a graceful Cape-Dutch concavo-convex gable
    profile = [
        (-hw, 0.0),
        (-hw, height * 0.18),
        (-hw * 0.86, height * 0.24),
        (-hw * 0.72, height * 0.44),
        (-hw * 0.50, height * 0.58),
        (-hw * 0.36, height * 0.78),
        (-hw * 0.22, height * 0.92),
        (0.0, height),
        (hw * 0.22, height * 0.92),
        (hw * 0.36, height * 0.78),
        (hw * 0.50, height * 0.58),
        (hw * 0.72, height * 0.44),
        (hw * 0.86, height * 0.24),
        (hw, height * 0.18),
        (hw, 0.0),
    ]
    hy = thickness * 0.5
    front_v = [bm.verts.new((px, -hy, pz)) for px, pz in profile]
    back_v = [bm.verts.new((px, hy, pz)) for px, pz in profile]
    bm.faces.new(front_v)
    bm.faces.new(list(reversed(back_v)))
    n = len(profile)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new([front_v[i], front_v[j], back_v[j], back_v[i]])
    gable_obj = add_mesh_object(name, bm, mat=mat, col=col, uv_scale=0.45)
    gable_obj.location = Vector(center)
    gable_obj.rotation_euler = Euler((0.0, 0.0, rot_z), "XYZ")
    objs.append(gable_obj)

    if trim_mat is not None:
        # Raised cream coping molding tracing the Cape-Dutch silhouette
        tbm = bmesh.new()
        ty = thickness * 0.5 + 0.06
        for i in range(len(profile) - 1):
            x0, z0 = profile[i]
            x1, z1 = profile[i + 1]
            dx, dz = x1 - x0, z1 - z0
            seg_len = math.hypot(dx, dz)
            if seg_len < 1e-4:
                continue
            nx, nz = -dz / seg_len * 0.11, dx / seg_len * 0.11
            if nz < 0 and abs(nx) < 0.05:
                continue
            p0 = (x0, -ty, z0)
            p1 = (x1, -ty, z1)
            p2 = (x1 + nx, -ty, z1 + nz)
            p3 = (x0 + nx, -ty, z0 + nz)
            q0 = (x0, ty, z0)
            q1 = (x1, ty, z1)
            q2 = (x1 + nx, ty, z1 + nz)
            q3 = (x0 + nx, ty, z0 + nz)
            vs = [tbm.verts.new(p) for p in (p0, p1, p2, p3, q0, q1, q2, q3)]
            tbm.faces.new([vs[0], vs[1], vs[2], vs[3]])
            tbm.faces.new([vs[7], vs[6], vs[5], vs[4]])
            tbm.faces.new([vs[3], vs[2], vs[6], vs[7]])
            tbm.faces.new([vs[0], vs[4], vs[5], vs[1]])
        trim_obj = add_mesh_object(f"{name}_Coping", tbm, mat=trim_mat, col=col, uv_scale=0.5)
        trim_obj.location = Vector(center)
        trim_obj.rotation_euler = Euler((0.0, 0.0, rot_z), "XYZ")
        objs.append(trim_obj)
    return objs


def add_wall_with_opening(name: str, center, width: float, height: float,
                          thickness: float, open_w: float, open_h: float,
                          sill_h: float = 0.0, open_offset_x: float = 0.0,
                          mat=None, col=None, rot_z: float = 0.0,
                          uv_scale: float = 0.45) -> bpy.types.Object:
    """Build a solid wall with a true walkable doorway or recessed window opening."""
    bm = bmesh.new()
    hw = width * 0.5
    ht = thickness * 0.5
    ox0 = max(-hw + 0.15, open_offset_x - open_w * 0.5)
    ox1 = min(hw - 0.15, open_offset_x + open_w * 0.5)
    oz0 = max(0.0, sill_h)
    oz1 = min(height - 0.12, sill_h + open_h)

    def _add_block(x0, x1, z0, z1):
        if x1 - x0 <= 1e-4 or z1 - z0 <= 1e-4:
            return
        cx = (x0 + x1) * 0.5
        cz = (z0 + z1) * 0.5
        ret = bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.scale(bm, vec=(x1 - x0, thickness, z1 - z0), verts=ret["verts"])
        bmesh.ops.translate(bm, vec=(cx, 0.0, cz), verts=ret["verts"])

    # Left pier
    _add_block(-hw, ox0, 0.0, height)
    # Right pier
    _add_block(ox1, hw, 0.0, height)
    # Header lintel above opening
    _add_block(ox0, ox1, oz1, height)
    # Sill apron below window (if any)
    if oz0 > 0.01:
        _add_block(ox0, ox1, 0.0, oz0)

    obj = add_mesh_object(name, bm, mat=mat, col=col, uv_scale=uv_scale)
    obj.location = Vector(center)
    obj.rotation_euler = Euler((0.0, 0.0, rot_z), "XYZ")
    return obj


def add_mullioned_window(name: str, center, width: float, height: float,
                         frame_mat, glass_mat, col=None, rot_z: float = 0.0,
                         cols: int = 3, rows: int = 2, depth: float = 0.14) -> list:
    """Multi-pane arched/framed retail or luxury window with crystal-clear glazing."""
    objs = []
    # Outer frame
    bm = bmesh.new()
    fw = 0.065
    hw, hh = width * 0.5, height * 0.5

    def _bar(cx, cy, cz, sx, sy, sz):
        r = bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.scale(bm, vec=(sx, sy, sz), verts=r["verts"])
        bmesh.ops.translate(bm, vec=(cx, cy, cz), verts=r["verts"])

    _bar(0, 0, hh - fw * 0.5, width, depth, fw)
    _bar(0, 0, -hh + fw * 0.5, width, depth + 0.05, fw * 1.2)
    _bar(-hw + fw * 0.5, 0, 0, fw, depth, height)
    _bar(hw - fw * 0.5, 0, 0, fw, depth, height)
    for c in range(1, cols):
        x = -hw + width * (c / cols)
        _bar(x, 0, 0, 0.036, depth * 0.72, height - fw * 2)
    for r in range(1, rows):
        z = -hh + height * (r / rows)
        _bar(0, 0, z, width - fw * 2, depth * 0.72, 0.034)

    f_obj = add_mesh_object(f"{name}_Frame", bm, mat=frame_mat, col=col, uv_scale=1.0)
    f_obj.location = Vector(center)
    f_obj.rotation_euler = Euler((0.0, 0.0, rot_z), "XYZ")
    objs.append(f_obj)

    g_obj = add_box(
        f"{name}_Glass",
        center,
        (width - fw * 1.6, 0.02, height - fw * 1.6),
        mat=glass_mat,
        col=col,
        rot_euler=(0.0, 0.0, rot_z),
    )
    objs.append(g_obj)
    return objs


# -----------------------------------------------------------------------------
# Image Packing & Texture Compression Helpers (keeps GLB <= 2.5 MB!)
# -----------------------------------------------------------------------------

def _array_to_blender_image(name: str, rgba: np.ndarray, is_non_color: bool = False,
                            use_jpeg: bool = True, jpeg_quality: int = 80) -> bpy.types.Image:
    """Save a uint8 or float32 HxWx4 array to compressed JPG/PNG and pack into Blender."""
    h, w, _ = rgba.shape
    if rgba.dtype != np.float32:
        arr = np.clip(rgba.astype(np.float32) / 255.0, 0.0, 1.0)
    else:
        arr = np.clip(rgba, 0.0, 1.0)
    # Blender image pixels are bottom-up RGBA flat float32
    flipped = np.flipud(arr).reshape(-1)
    tmp_img = bpy.data.images.new(name + "_raw", width=w, height=h, alpha=(not use_jpeg))
    tmp_img.pixels.foreach_set(flipped)

    ext = "jpg" if use_jpeg else "png"
    out_path = os.path.join(TMP_TEX_DIR, f"{name}.{ext}")
    scene = bpy.context.scene
    prev_fmt = scene.render.image_settings.file_format
    prev_q = scene.render.image_settings.quality
    prev_cm = scene.render.image_settings.color_mode
    scene.render.image_settings.file_format = "JPEG" if use_jpeg else "PNG"
    scene.render.image_settings.quality = jpeg_quality
    scene.render.image_settings.color_mode = "RGB" if use_jpeg else "RGBA"
    tmp_img.save_render(out_path, scene=scene)
    scene.render.image_settings.file_format = prev_fmt
    scene.render.image_settings.quality = prev_q
    scene.render.image_settings.color_mode = prev_cm
    bpy.data.images.remove(tmp_img)

    img = bpy.data.images.load(out_path, check_existing=False)
    img.name = name
    img.colorspace_settings.name = "Non-Color" if is_non_color else "sRGB"
    img.pack()
    return img


def load_repo_texture(rel_path: str, max_dim: int = 512, is_non_color: bool = False,
                      tint_rgb=None, brightness: float = 1.0,
                      jpeg_quality: int = 78) -> bpy.types.Image:
    """Load a repo PBR JPG, downscale to max_dim, optionally tint, and re-pack compactly."""
    full_path = os.path.join(PBR_ROOT, rel_path)
    if not os.path.exists(full_path):
        raise FileNotFoundError(f"Missing repo PBR texture: {full_path}")
    raw = bpy.data.images.load(full_path, check_existing=False)
    w, h = raw.size
    if max(w, h) > max_dim:
        scale = max_dim / float(max(w, h))
        nw = max(64, int(round(w * scale)))
        nh = max(64, int(round(h * scale)))
        raw.scale(nw, nh)
        w, h = nw, nh
    px = np.empty(w * h * 4, dtype=np.float32)
    raw.pixels.foreach_get(px)
    bpy.data.images.remove(raw)
    arr = np.flipud(px.reshape((h, w, 4)))
    if not is_non_color:
        if tint_rgb is not None:
            arr[:, :, 0] *= tint_rgb[0]
            arr[:, :, 1] *= tint_rgb[1]
            arr[:, :, 2] *= tint_rgb[2]
        if brightness != 1.0:
            arr[:, :, :3] *= brightness
    safe_name = rel_path.replace("/", "_").replace(".", "_")
    if tint_rgb is not None or brightness != 1.0:
        safe_name += f"_t{int(brightness*100)}"
    return _array_to_blender_image(
        safe_name, arr, is_non_color=is_non_color, use_jpeg=True, jpeg_quality=jpeg_quality
    )


def _height_to_normal(height_2d: np.ndarray, strength: float = 2.0) -> np.ndarray:
    """Convert a float32 HxW height field into an OpenGL/glTF tangent-space normal map."""
    gx = np.roll(height_2d, -1, axis=1) - np.roll(height_2d, 1, axis=1)
    gy = np.roll(height_2d, -1, axis=0) - np.roll(height_2d, 1, axis=0)
    nx = -gx * strength
    ny = gy * strength
    nz = np.ones_like(height_2d)
    norm = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
    h, w = height_2d.shape
    out = np.ones((h, w, 4), dtype=np.float32)
    out[:, :, 0] = (nx / norm) * 0.5 + 0.5
    out[:, :, 1] = (ny / norm) * 0.5 + 0.5
    out[:, :, 2] = (nz / norm) * 0.5 + 0.5
    return out


# -----------------------------------------------------------------------------
# PBR Material Builders (100% glTF-Native Principled BSDF)
# -----------------------------------------------------------------------------

def _new_principled(name: str):
    if name in bpy.data.materials:
        return bpy.data.materials[name], None, None
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat, nt, bsdf


def _attach_tex(nt, bsdf, img: bpy.types.Image, target: str, normal_strength: float = 0.8):
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    if target == "Base Color":
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    elif target == "Roughness":
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Roughness"])
    elif target == "Normal":
        nmap = nt.nodes.new("ShaderNodeNormalMap")
        nmap.inputs["Strength"].default_value = normal_strength
        nt.links.new(tex.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    elif target == "Alpha":
        nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
    return tex


def make_pbr_mat_from_repo(name: str, folder: str, prefix: str = "",
                           max_dim: int = 512, tint_rgb=None,
                           brightness: float = 1.0, normal_strength: float = 0.75,
                           metallic: float = 0.0) -> bpy.types.Material:
    mat, nt, bsdf = _new_principled(name)
    if nt is None:
        return mat
    bsdf.inputs["Metallic"].default_value = metallic
    alb = load_repo_texture(
        f"{folder}/{prefix}albedo.jpg", max_dim=max_dim,
        is_non_color=False, tint_rgb=tint_rgb, brightness=brightness,
    )
    nrm = load_repo_texture(
        f"{folder}/{prefix}normal.jpg", max_dim=max_dim, is_non_color=True,
    )
    rgh = load_repo_texture(
        f"{folder}/{prefix}roughness.jpg", max_dim=max_dim, is_non_color=True,
    )
    _attach_tex(nt, bsdf, alb, "Base Color")
    _attach_tex(nt, bsdf, rgh, "Roughness")
    _attach_tex(nt, bsdf, nrm, "Normal", normal_strength=normal_strength)
    return mat


def make_stucco_mat(name: str, base_rgb=(0.89, 0.84, 0.74), rough: float = 0.78,
                    size: int = 256) -> bpy.types.Material:
    mat, nt, bsdf = _new_principled(name)
    if nt is None:
        return mat
    rng = np.random.default_rng(abs(hash(name)) % (2**32))
    noise = rng.normal(0.0, 1.0, (size, size)).astype(np.float32)
    # Soften slightly via 3x3 box blur
    smooth = (
        noise + np.roll(noise, 1, 0) + np.roll(noise, -1, 0)
        + np.roll(noise, 1, 1) + np.roll(noise, -1, 1)
    ) / 5.0
    alb = np.ones((size, size, 4), dtype=np.float32)
    for c in range(3):
        alb[:, :, c] = np.clip(base_rgb[c] + smooth * 0.035, 0.02, 0.98)
    rgh = np.ones((size, size, 4), dtype=np.float32)
    r_val = np.clip(rough + smooth * 0.08, 0.25, 0.96)
    rgh[:, :, 0] = r_val
    rgh[:, :, 1] = r_val
    rgh[:, :, 2] = r_val
    nrm = _height_to_normal(smooth, strength=1.1)

    _attach_tex(nt, bsdf, _array_to_blender_image(f"{name}_alb", alb, False, True, 75), "Base Color")
    _attach_tex(nt, bsdf, _array_to_blender_image(f"{name}_rgh", rgh, True, True, 72), "Roughness")
    _attach_tex(nt, bsdf, _array_to_blender_image(f"{name}_nrm", nrm, True, True, 75), "Normal", 0.55)
    return mat


def make_terracotta_tile_mat(name: str = "Mat_TerracottaTile", size: int = 384) -> bpy.types.Material:
    """Curved overlapping Cape/Mediterranean terracotta roof tiles with shadow ribs."""
    mat, nt, bsdf = _new_principled(name)
    if nt is None:
        return mat
    rng = np.random.default_rng(909)
    y = np.linspace(0, 1, size, endpoint=False)[:, None]
    x = np.linspace(0, 1, size, endpoint=False)[None, :]
    cols, rows = 10.0, 7.0
    col_id = np.floor(x * cols).astype(np.int32)
    row_id = np.floor(y * rows).astype(np.int32)
    u = (x * cols) % 1.0
    v = (y * rows) % 1.0

    # Arch profile across each barrel tile + overlap step per row
    arch = np.sin(u * math.pi)
    overlap = np.clip(v * 1.15, 0.0, 1.0)
    lip_shadow = np.where(v < 0.11, 0.55 + v * 4.0, 1.0)
    groove_shadow = np.where((u < 0.08) | (u > 0.92), 0.62, 1.0)
    tile_var = ((col_id * 37 + row_id * 91) % 17) / 17.0 - 0.5
    grain = rng.normal(0.0, 0.025, (size, size)).astype(np.float32)

    shade = (0.76 + 0.24 * arch) * lip_shadow * groove_shadow
    alb = np.ones((size, size, 4), dtype=np.float32)
    alb[:, :, 0] = np.clip((0.58 + tile_var * 0.08 + grain) * shade, 0.05, 0.95)
    alb[:, :, 1] = np.clip((0.24 + tile_var * 0.04 + grain) * shade, 0.03, 0.85)
    alb[:, :, 2] = np.clip((0.15 + tile_var * 0.03 + grain) * shade, 0.02, 0.75)

    height = arch * 0.65 + overlap * 0.35 + grain * 0.3
    nrm = _height_to_normal(height, strength=3.2)
    rgh = np.ones((size, size, 4), dtype=np.float32)
    rv = np.clip(0.68 - 0.12 * arch + grain, 0.35, 0.92)
    rgh[:, :, :3] = rv[:, :, None]

    _attach_tex(nt, bsdf, _array_to_blender_image(f"{name}_alb", alb, False, True, 78), "Base Color")
    _attach_tex(nt, bsdf, _array_to_blender_image(f"{name}_rgh", rgh, True, True, 72), "Roughness")
    _attach_tex(nt, bsdf, _array_to_blender_image(f"{name}_nrm", nrm, True, True, 78), "Normal", 0.95)
    return mat


def make_wood_mat(name: str, base_rgb=(0.30, 0.17, 0.09), rough: float = 0.36,
                  planks: int = 8, size: int = 256) -> bpy.types.Material:
    mat, nt, bsdf = _new_principled(name)
    if nt is None:
        return mat
    rng = np.random.default_rng(abs(hash(name)) % (2**32))
    y = np.linspace(0, 1, size, endpoint=False)[:, None]
    x = np.linspace(0, 1, size, endpoint=False)[None, :]
    plank_idx = np.floor(y * planks).astype(np.int32)
    pv = (y * planks) % 1.0
    seam = np.where((pv < 0.035) | (pv > 0.965), 0.42, 1.0)
    grain = np.sin(y * 95.0 + np.sin(x * 18.0 + plank_idx * 1.7) * 2.4) * 0.5 + 0.5
    p_tone = ((plank_idx * 53) % 11) / 11.0 - 0.5
    fine = rng.normal(0.0, 0.015, (size, size)).astype(np.float32)

    alb = np.ones((size, size, 4), dtype=np.float32)
    for c in range(3):
        alb[:, :, c] = np.clip(
            (base_rgb[c] * (0.85 + 0.25 * grain + p_tone * 0.14) + fine) * seam,
            0.02, 0.95
        )
    rgh = np.ones((size, size, 4), dtype=np.float32)
    rv = np.clip(rough + (1.0 - grain) * 0.10 + (1.0 - seam) * 0.35, 0.12, 0.92)
    rgh[:, :, :3] = rv[:, :, None]
    nrm = _height_to_normal(seam * 0.5 + grain * 0.15, strength=2.0)

    _attach_tex(nt, bsdf, _array_to_blender_image(f"{name}_alb", alb, False, True, 78), "Base Color")
    _attach_tex(nt, bsdf, _array_to_blender_image(f"{name}_rgh", rgh, True, True, 72), "Roughness")
    _attach_tex(nt, bsdf, _array_to_blender_image(f"{name}_nrm", nrm, True, True, 75), "Normal", 0.65)
    return mat


def make_stone_granite_mat(name: str, base_rgb=(0.11, 0.11, 0.12),
                           vein_rgb=(0.32, 0.30, 0.28), rough: float = 0.22,
                           size: int = 256) -> bpy.types.Material:
    mat, nt, bsdf = _new_principled(name)
    if nt is None:
        return mat
    rng = np.random.default_rng(abs(hash(name)) % (2**32))
    y = np.linspace(0, 1, size, endpoint=False)[:, None]
    x = np.linspace(0, 1, size, endpoint=False)[None, :]
    speck = rng.normal(0.0, 1.0, (size, size)).astype(np.float32)
    vein = np.abs(np.sin((x * 4.5 + y * 2.8) * math.pi + np.sin(y * 12.0) * 0.8))
    vein_mask = np.clip((1.0 - vein) ** 5.0, 0.0, 1.0)
    alb = np.ones((size, size, 4), dtype=np.float32)
    for c in range(3):
        v = base_rgb[c] * (1.0 - vein_mask * 0.55) + vein_rgb[c] * (vein_mask * 0.55)
        alb[:, :, c] = np.clip(v + speck * 0.025, 0.02, 0.96)
    rgh = np.ones((size, size, 4), dtype=np.float32)
    rv = np.clip(rough + np.abs(speck) * 0.06, 0.08, 0.75)
    rgh[:, :, :3] = rv[:, :, None]
    _attach_tex(nt, bsdf, _array_to_blender_image(f"{name}_alb", alb, False, True, 78), "Base Color")
    _attach_tex(nt, bsdf, _array_to_blender_image(f"{name}_rgh", rgh, True, True, 72), "Roughness")
    return mat


def make_leather_mat(name: str, base_rgb=(0.24, 0.06, 0.05), rough: float = 0.42) -> bpy.types.Material:
    mat, nt, bsdf = _new_principled(name)
    if nt is None:
        return mat
    bsdf.inputs["Base Color"].default_value = (*base_rgb, 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = 0.18
        bsdf.inputs["Coat Roughness"].default_value = 0.35
    return mat


def make_metal_mat(name: str, base_rgb=(0.14, 0.15, 0.16), metallic: float = 0.88,
                   rough: float = 0.34) -> bpy.types.Material:
    mat, nt, bsdf = _new_principled(name)
    if nt is None:
        return mat
    bsdf.inputs["Base Color"].default_value = (*base_rgb, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = rough
    return mat


def make_glass_mat(name: str = "Mat_ClearGlass", tint=(0.18, 0.30, 0.36),
                   alpha: float = 0.22, rough: float = 0.05) -> bpy.types.Material:
    mat, nt, bsdf = _new_principled(name)
    if nt is None:
        return mat
    bsdf.inputs["Base Color"].default_value = (*tint, 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = 0.02
    bsdf.inputs["Alpha"].default_value = alpha
    if "IOR" in bsdf.inputs:
        bsdf.inputs["IOR"].default_value = 1.45
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.35
    mat.blend_method = "BLEND"
    return mat


def make_emissive_mat(name: str, color=(1.0, 0.85, 0.58), strength: float = 3.2,
                      rough: float = 0.2) -> bpy.types.Material:
    mat, nt, bsdf = _new_principled(name)
    if nt is None:
        return mat
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Emission Color"].default_value = (*color, 1.0)
    bsdf.inputs["Emission Strength"].default_value = strength
    return mat


def make_water_mat(name: str = "Mat_FountainWater") -> bpy.types.Material:
    mat, nt, bsdf = _new_principled(name)
    if nt is None:
        return mat
    bsdf.inputs["Base Color"].default_value = (0.14, 0.42, 0.48, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.06
    bsdf.inputs["Alpha"].default_value = 0.72
    mat.blend_method = "BLEND"
    return mat


# -----------------------------------------------------------------------------
# Pure-NumPy Crisp Signage & Tactical Display Renderer
# -----------------------------------------------------------------------------

_FONT_5X7 = {
    "A": ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
    "B": ["11110", "10001", "10001", "11110", "10001", "10001", "11110"],
    "C": ["01111", "10000", "10000", "10000", "10000", "10000", "01111"],
    "D": ["11110", "10001", "10001", "10001", "10001", "10001", "11110"],
    "E": ["11111", "10000", "10000", "11110", "10000", "10000", "11111"],
    "F": ["11111", "10000", "10000", "11110", "10000", "10000", "10000"],
    "G": ["01111", "10000", "10000", "10111", "10001", "10001", "01110"],
    "H": ["10001", "10001", "10001", "11111", "10001", "10001", "10001"],
    "I": ["11111", "00100", "00100", "00100", "00100", "00100", "11111"],
    "J": ["00111", "00010", "00010", "00010", "10010", "10010", "01100"],
    "K": ["10001", "10010", "10100", "11000", "10100", "10010", "10001"],
    "L": ["10000", "10000", "10000", "10000", "10000", "10000", "11111"],
    "M": ["10001", "11011", "10101", "10001", "10001", "10001", "10001"],
    "N": ["10001", "11001", "10101", "10011", "10001", "10001", "10001"],
    "O": ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
    "P": ["11110", "10001", "10001", "11110", "10000", "10000", "10000"],
    "Q": ["01110", "10001", "10001", "10001", "10101", "10010", "01101"],
    "R": ["11110", "10001", "10001", "11110", "10100", "10010", "10001"],
    "S": ["01111", "10000", "10000", "01110", "00001", "00001", "11110"],
    "T": ["11111", "00100", "00100", "00100", "00100", "00100", "00100"],
    "U": ["10001", "10001", "10001", "10001", "10001", "10001", "01110"],
    "V": ["10001", "10001", "10001", "10001", "10001", "01010", "00100"],
    "W": ["10001", "10001", "10001", "10001", "10101", "11011", "10001"],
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
    "9": ["01110", "10001", "10001", "01111", "00001", "00010", "01100"],
    "'": ["00100", "00100", "01000", "00000", "00000", "00000", "00000"],
    "-": ["00000", "00000", "00000", "11111", "00000", "00000", "00000"],
    "&": ["01100", "10010", "10100", "01000", "10101", "10010", "01101"],
    ".": ["00000", "00000", "00000", "00000", "00000", "01100", "01100"],
    ":": ["00000", "00100", "00100", "00000", "00100", "00100", "00000"],
    "/": ["00001", "00010", "00010", "00100", "01000", "01000", "10000"],
    " ": ["00000", "00000", "00000", "00000", "00000", "00000", "00000"],
}


def _draw_text(canvas: np.ndarray, text: str, cx: int, cy: int, scale: int,
               color_rgb, shadow: bool = True) -> None:
    text = text.upper()
    char_w = 6 * scale
    total_w = len(text) * char_w - scale
    start_x = int(cx - total_w // 2)
    start_y = int(cy - (7 * scale) // 2)
    h, w, _ = canvas.shape
    for idx, ch in enumerate(text):
        glyph = _FONT_5X7.get(ch, _FONT_5X7[" "])
        gx = start_x + idx * char_w
        for r, row in enumerate(glyph):
            for c, bit in enumerate(row):
                if bit != "1":
                    continue
                x0 = max(0, gx + c * scale)
                x1 = min(w, gx + (c + 1) * scale)
                y0 = max(0, start_y + r * scale)
                y1 = min(h, start_y + (r + 1) * scale)
                if shadow:
                    sx0, sx1 = min(w, x0 + max(1, scale // 2)), min(w, x1 + max(1, scale // 2))
                    sy0, sy1 = min(h, y0 + max(1, scale // 2)), min(h, y1 + max(1, scale // 2))
                    canvas[sy0:sy1, sx0:sx1, :3] *= 0.35
                canvas[y0:y1, x0:x1, 0] = color_rgb[0]
                canvas[y0:y1, x0:x1, 1] = color_rgb[1]
                canvas[y0:y1, x0:x1, 2] = color_rgb[2]


def make_sign_mat(name: str, line1: str, line2: str = "",
                  bg_rgb=(0.09, 0.14, 0.11), border_rgb=(0.82, 0.68, 0.32),
                  text_rgb=(0.95, 0.88, 0.66), width: int = 512, height: int = 160,
                  emissive: float = 0.15) -> bpy.types.Material:
    mat, nt, bsdf = _new_principled(name)
    if nt is None:
        return mat
    canvas = np.ones((height, width, 4), dtype=np.float32)
    canvas[:, :, 0] = bg_rgb[0]
    canvas[:, :, 1] = bg_rgb[1]
    canvas[:, :, 2] = bg_rgb[2]

    # Subtle vertical sheen gradient
    grad = np.linspace(1.08, 0.88, height)[:, None, None]
    canvas[:, :, :3] = np.clip(canvas[:, :, :3] * grad, 0.0, 1.0)

    # Double architectural brass border
    for b0, b1 in ((6, 10), (14, 16)):
        canvas[b0:b1, b0:width - b0, :3] = border_rgb
        canvas[height - b1:height - b0, b0:width - b0, :3] = border_rgb
        canvas[b0:height - b0, b0:b1, :3] = border_rgb
        canvas[b0:height - b0, width - b1:width - b0, :3] = border_rgb

    if line2:
        s1 = max(2, min(6, int((width - 56) / max(len(line1) * 6, 1))))
        s2 = max(2, min(4, int((width - 70) / max(len(line2) * 6, 1))))
        _draw_text(canvas, line1, width // 2, int(height * 0.38), s1, text_rgb)
        canvas[int(height * 0.58):int(height * 0.60), width // 6:width * 5 // 6, :3] = border_rgb
        _draw_text(canvas, line2, width // 2, int(height * 0.74), s2, border_rgb)
    else:
        s1 = max(2, min(7, int((width - 52) / max(len(line1) * 6, 1))))
        _draw_text(canvas, line1, width // 2, height // 2, s1, text_rgb)

    img = _array_to_blender_image(f"{name}_sign", canvas, False, True, 82)
    tex = _attach_tex(nt, bsdf, img, "Base Color")
    bsdf.inputs["Roughness"].default_value = 0.36
    bsdf.inputs["Metallic"].default_value = 0.15
    if emissive > 0.0:
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = emissive
    return mat


def make_clock_face_mat(name: str = "Mat_SamLevyClockFace", size: int = 256) -> bpy.types.Material:
    mat, nt, bsdf = _new_principled(name)
    if nt is None:
        return mat
    yy, xx = np.mgrid[0:size, 0:size]
    cx, cy = size * 0.5, size * 0.5
    dx, dy = (xx - cx) / (size * 0.5), (yy - cy) / (size * 0.5)
    r = np.sqrt(dx * dx + dy * dy)
    canvas = np.ones((size, size, 4), dtype=np.float32)
    canvas[:, :, :3] = (0.94, 0.90, 0.80)
    # Dark bronze outer rim
    rim = (r > 0.84) & (r <= 1.0)
    canvas[rim, :3] = (0.14, 0.11, 0.08)
    inner_ring = (r > 0.78) & (r <= 0.82)
    canvas[inner_ring, :3] = (0.68, 0.54, 0.24)
    # 12 hour tick marks
    ang = np.arctan2(dy, dx)
    for h in range(12):
        ta = h * (2.0 * math.pi / 12.0)
        da = np.abs(np.arctan2(np.sin(ang - ta), np.cos(ang - ta)))
        tick = (da < 0.035) & (r > 0.62) & (r < 0.76)
        canvas[tick, :3] = (0.09, 0.09, 0.10)
    # Clock hands (set to 16:45 golden afternoon)
    for ha, hlen, hthk in ((-0.75, 0.48, 0.035), (2.25, 0.64, 0.024)):
        proj = dx * math.cos(ha) + dy * math.sin(ha)
        perp = np.abs(-dx * math.sin(ha) + dy * math.cos(ha))
        hand = (proj > -0.05) & (proj < hlen) & (perp < hthk)
        canvas[hand, :3] = (0.08, 0.07, 0.07)
    canvas[r < 0.06, :3] = (0.72, 0.56, 0.24)
    img = _array_to_blender_image(name, canvas, False, True, 82)
    tex = _attach_tex(nt, bsdf, img, "Base Color")
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
    bsdf.inputs["Emission Strength"].default_value = 0.35
    bsdf.inputs["Roughness"].default_value = 0.22
    return mat


def make_tactical_screen_mat(name: str, title: str, subtitle: str,
                             accent_rgb=(0.18, 0.86, 0.78),
                             width: int = 512, height: int = 288) -> bpy.types.Material:
    """High-contrast glowing Boardroom tactical map / Harare ZESA grid screen."""
    mat, nt, bsdf = _new_principled(name)
    if nt is None:
        return mat
    canvas = np.ones((height, width, 4), dtype=np.float32)
    canvas[:, :, :3] = (0.03, 0.06, 0.09)
    # Subtle coordinate grid
    canvas[::24, :, :3] = (0.06, 0.13, 0.17)
    canvas[:, ::32, :3] = (0.06, 0.13, 0.17)
    # Top header bar
    canvas[0:44, :, :3] = (0.05, 0.14, 0.20)
    canvas[44:47, :, :3] = accent_rgb
    _draw_text(canvas, title, width // 2, 22, 3, (0.90, 0.97, 1.0), shadow=False)

    # Stylized Harare sector nodes & feeder routes
    nodes = [(110, 125), (215, 165), (320, 118), (395, 192), (165, 220), (285, 210)]
    yy, xx = np.mgrid[0:height, 0:width]
    for i in range(len(nodes) - 1):
        x0, y0 = nodes[i]
        x1, y1 = nodes[i + 1]
        for t in np.linspace(0.0, 1.0, 60):
            px = int(x0 + (x1 - x0) * t)
            py = int(y0 + (y1 - y0) * t)
            canvas[max(48, py - 1):min(height - 32, py + 2), max(4, px - 1):min(width - 4, px + 2), :3] = (
                accent_rgb[0] * 0.65, accent_rgb[1] * 0.65, accent_rgb[2] * 0.65
            )
    for idx, (nx, ny) in enumerate(nodes):
        dist = np.sqrt((xx - nx) ** 2 + (yy - ny) ** 2)
        ring = (dist > 8) & (dist < 12)
        core = dist <= 5
        col = (0.96, 0.42, 0.22) if idx == 2 else accent_rgb
        canvas[ring, :3] = col
        canvas[core, :3] = (1.0, 0.96, 0.85)

    # Telemetry bars on right edge
    for b in range(5):
        bx = width - 85 + b * 14
        bh = 35 + ((b * 29 + len(title) * 11) % 75)
        canvas[height - 38 - bh:height - 38, bx:bx + 9, :3] = accent_rgb

    # Bottom status line
    canvas[height - 30:height, :, :3] = (0.04, 0.10, 0.14)
    _draw_text(canvas, subtitle, width // 2, height - 15, 2, accent_rgb, shadow=False)

    img = _array_to_blender_image(name, canvas, False, True, 80)
    tex = _attach_tex(nt, bsdf, img, "Base Color")
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
    bsdf.inputs["Emission Strength"].default_value = 1.65
    bsdf.inputs["Roughness"].default_value = 0.14
    return mat


# -----------------------------------------------------------------------------
# Organic Leaf-Card Foliage & Royal Palm Builders (ZERO sphere/cone trees!)
# -----------------------------------------------------------------------------

def make_leaf_card_mat(name: str = "Mat_HighveldLeafCards",
                       base_green=(0.10, 0.24, 0.08),
                       tip_tint=(0.20, 0.36, 0.11),
                       size: int = 256) -> bpy.types.Material:
    """Alpha-cutout fine feathery compound-leaf cluster card for Harare Msasa trees."""
    mat, nt, bsdf = _new_principled(name)
    if nt is None:
        return mat
    canvas = np.zeros((size, size, 4), dtype=np.float32)
    yy, xx = np.mgrid[0:size, 0:size]
    u = (xx / float(size)) * 2.0 - 1.0
    v = (yy / float(size)) * 2.0 - 1.0

    # Central fine woody twig & 4 side twigs
    stem = (np.abs(u) < 0.022) & (v > -0.94) & (v < 0.80)
    canvas[stem, :3] = (0.20, 0.14, 0.09)
    canvas[stem, 3] = 1.0

    rng = random.Random(409)
    leaves = []
    # Build feathery pinnate Msasa-like leaflet sprays
    for row_v in (-0.72, -0.50, -0.28, -0.06, 0.16, 0.38, 0.58, 0.74):
        spread = 0.72 * (1.0 - abs(row_v) * 0.52)
        for side in (-1.0, 1.0):
            for tier_x in (0.35, 0.78):
                lx = side * spread * tier_x + rng.uniform(-0.04, 0.04)
                ly = row_v + rng.uniform(-0.04, 0.04)
                ang = side * rng.uniform(0.55, 1.15)
                rx = rng.uniform(0.065, 0.095)
                ry = rng.uniform(0.14, 0.19)
                leaves.append((lx, ly, ang, rx, ry))
    leaves.append((0.0, 0.82, 0.0, 0.08, 0.16))
    for lx, ly, ang, rx, ry in leaves:
        ca, sa = math.cos(ang), math.sin(ang)
        du = (u - lx) * ca - (v - ly) * sa
        dv = (u - lx) * sa + (v - ly) * ca
        taper = 1.0 - 0.38 * np.clip(dv / max(ry, 1e-4), -1.0, 1.0)
        d = (du / (rx * taper + 1e-4)) ** 2 + (dv / ry) ** 2
        mask = d <= 1.0
        var = rng.uniform(-0.03, 0.04)
        mix = np.clip((dv / ry) * 0.5 + 0.5, 0.0, 1.0)
        vein = np.where(np.abs(du) < 0.012, 1.14, 1.0)
        for c in range(3):
            col_c = (base_green[c] * (1.0 - mix) + tip_tint[c] * mix + var) * vein
            canvas[mask, c] = np.clip(col_c[mask], 0.03, 0.72)
        canvas[mask, 3] = 1.0

    img = _array_to_blender_image(name, canvas, False, use_jpeg=False)
    tex = _attach_tex(nt, bsdf, img, "Base Color")
    nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
    bsdf.inputs["Roughness"].default_value = 0.64
    mat.blend_method = "CLIP"
    mat.alpha_threshold = 0.45
    mat.use_backface_culling = False
    return mat


def make_palm_frond_mat(name: str = "Mat_RoyalPalmFrond", size: int = 256) -> bpy.types.Material:
    """Alpha-cutout feathered palm frond texture for Borrowdale palms."""
    mat, nt, bsdf = _new_principled(name)
    if nt is None:
        return mat
    canvas = np.zeros((size, size, 4), dtype=np.float32)
    yy, xx = np.mgrid[0:size, 0:size]
    u = (xx / float(size)) * 2.0 - 1.0
    v = yy / float(size)  # 0 at base, 1 at tip
    # Central rachis rib
    rib = np.abs(u) < (0.045 * (1.0 - v * 0.7))
    canvas[rib, :3] = (0.30, 0.42, 0.16)
    canvas[rib, 3] = 1.0

    # Feathered pinnae blades fanning outward
    envelope = np.sin(np.clip(v, 0.02, 0.99) * math.pi) ** 0.65 * 0.92
    blade_phase = np.sin((v * 26.0 - np.abs(u) * 6.5) * math.pi)
    mask = (np.abs(u) <= envelope) & (blade_phase > -0.25) & (v > 0.06)
    shade = 0.78 + 0.25 * (1.0 - np.abs(u) / (envelope + 1e-4))
    canvas[mask, 0] = np.clip(0.16 * shade[mask], 0.04, 0.7)
    canvas[mask, 1] = np.clip(0.38 * shade[mask], 0.08, 0.75)
    canvas[mask, 2] = np.clip(0.13 * shade[mask], 0.03, 0.6)
    canvas[mask, 3] = 1.0

    img = _array_to_blender_image(name, canvas, False, use_jpeg=False)
    tex = _attach_tex(nt, bsdf, img, "Base Color")
    nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
    bsdf.inputs["Roughness"].default_value = 0.54
    mat.blend_method = "CLIP"
    mat.alpha_threshold = 0.4
    mat.use_backface_culling = False
    return mat


def _add_branch_segment(bm, p0: Vector, p1: Vector, r0: float, r1: float, segs: int = 6):
    vec = p1 - p0
    length = vec.length
    if length < 1e-4:
        return
    z_axis = vec.normalized()
    up = Vector((0, 0, 1)) if abs(z_axis.z) < 0.92 else Vector((1, 0, 0))
    x_axis = up.cross(z_axis).normalized()
    y_axis = z_axis.cross(x_axis).normalized()
    ring0, ring1 = [], []
    for i in range(segs):
        a = (2.0 * math.pi * i) / segs
        ca, sa = math.cos(a), math.sin(a)
        d = x_axis * ca + y_axis * sa
        ring0.append(bm.verts.new(p0 + d * r0))
        ring1.append(bm.verts.new(p1 + d * r1))
    for i in range(segs):
        j = (i + 1) % segs
        bm.faces.new([ring0[i], ring0[j], ring1[j], ring1[i]])


def build_organic_tree(name: str, base_pos, trunk_mat, leaf_mat, col=None,
                       height: float = 5.4, canopy_radius: float = 2.6,
                       seed: int = 101) -> list:
    """Build an authentic branching Msasa/highveld tree with intersecting leaf cards."""
    rng = random.Random(seed)
    base = Vector(base_pos)
    tbm = bmesh.new()
    trunk_h = height * 0.46
    mid = Vector((rng.uniform(-0.12, 0.12), rng.uniform(-0.12, 0.12), trunk_h * 0.55))
    fork = Vector((rng.uniform(-0.16, 0.16), rng.uniform(-0.16, 0.16), trunk_h))
    r_base = max(0.16, height * 0.042)
    _add_branch_segment(tbm, Vector((0, 0, 0)), mid, r_base, r_base * 0.78, segs=7)
    _add_branch_segment(tbm, mid, fork, r_base * 0.78, r_base * 0.62, segs=7)

    crown_tips = []
    n_limbs = 6
    for i in range(n_limbs):
        az = (2.0 * math.pi * i) / n_limbs + rng.uniform(-0.28, 0.28)
        elev = rng.uniform(0.42, 0.85)
        limb_len = canopy_radius * rng.uniform(0.75, 1.08)
        dir_v = Vector((math.cos(az) * math.cos(elev), math.sin(az) * math.cos(elev), math.sin(elev)))
        elbow = fork + dir_v * (limb_len * 0.52)
        tip = fork + dir_v * limb_len + Vector((0, 0, rng.uniform(-0.15, 0.35)))
        _add_branch_segment(tbm, fork, elbow, r_base * 0.45, r_base * 0.26, segs=5)
        _add_branch_segment(tbm, elbow, tip, r_base * 0.26, r_base * 0.11, segs=5)
        crown_tips.append(elbow)
        crown_tips.append(tip)
        # Secondary fork twig
        az2 = az + rng.uniform(-0.65, 0.65)
        sub_tip = elbow + Vector((math.cos(az2), math.sin(az2), rng.uniform(0.3, 0.7))).normalized() * (limb_len * 0.55)
        _add_branch_segment(tbm, elbow, sub_tip, r_base * 0.20, r_base * 0.08, segs=4)
        crown_tips.append(sub_tip)

    trunk_obj = add_mesh_object(f"{name}_Trunk", tbm, mat=trunk_mat, col=col, uv_scale=0.8, smooth=True)
    trunk_obj.location = base

    # Build crossed botanical leaf-card clusters at every branch tip & upper crown
    lbm = bmesh.new()
    uv_layer = lbm.loops.layers.uv.verify()
    crown_tips.append(fork + Vector((0, 0, height * 0.46)))
    for tip in crown_tips:
        for k in range(3):
            card_w = canopy_radius * rng.uniform(0.42, 0.62)
            card_h = card_w * rng.uniform(0.95, 1.2)
            rot = Euler((
                rng.uniform(-0.75, 0.75),
                rng.uniform(-0.75, 0.75),
                rng.uniform(0.0, math.tau),
            ), "XYZ").to_matrix()
            jitter = Vector((rng.uniform(-0.35, 0.35), rng.uniform(-0.35, 0.35), rng.uniform(-0.18, 0.28)))
            c = tip + jitter
            # Slight folded V-card (2 quads) for volume from all angles
            hw, hh = card_w * 0.5, card_h * 0.5
            pts = [
                (-hw, 0.08, -hh), (0.0, -0.08, -hh), (hw, 0.08, -hh),
                (-hw, 0.08, hh), (0.0, -0.08, hh), (hw, 0.08, hh),
            ]
            uvs = [(0, 0), (0.5, 0), (1, 0), (0, 1), (0.5, 1), (1, 1)]
            vs = [lbm.verts.new(c + rot @ Vector(p)) for p in pts]
            for q_idx in ((0, 1, 4, 3), (1, 2, 5, 4)):
                f = lbm.faces.new([vs[idx] for idx in q_idx])
                for loop, idx in zip(f.loops, q_idx):
                    loop[uv_layer].uv = uvs[idx]

    leaf_obj = add_mesh_object(f"{name}_Foliage", lbm, mat=leaf_mat, col=col, smooth=False)
    leaf_obj.location = base
    return [trunk_obj, leaf_obj]


def build_royal_palm(name: str, base_pos, trunk_mat, frond_mat, col=None,
                     height: float = 6.8, seed: int = 202) -> list:
    """Build a Borrowdale courtyard/estate Royal Palm with arching frond cards."""
    rng = random.Random(seed)
    base = Vector(base_pos)
    tbm = bmesh.new()
    segs_v = 7
    lean_x = rng.uniform(-0.35, 0.35)
    lean_y = rng.uniform(-0.35, 0.35)
    pts = []
    for i in range(segs_v + 1):
        t = i / float(segs_v)
        pts.append(Vector((lean_x * t * t, lean_y * t * t, height * t)))
    for i in range(segs_v):
        t0, t1 = i / float(segs_v), (i + 1) / float(segs_v)
        r0 = 0.24 * (1.0 - 0.36 * t0) + (0.04 if i == 0 else 0.0)
        r1 = 0.24 * (1.0 - 0.36 * t1)
        _add_branch_segment(tbm, pts[i], pts[i + 1], r0, r1, segs=8)
    trunk_obj = add_mesh_object(f"{name}_Trunk", tbm, mat=trunk_mat, col=col, uv_scale=1.0, smooth=True)
    trunk_obj.location = base

    # Arching palm fronds radiating from crown
    fbm = bmesh.new()
    uv_layer = fbm.loops.layers.uv.verify()
    crown = pts[-1]
    n_fronds = 11
    for i in range(n_fronds):
        az = (math.tau * i) / n_fronds + rng.uniform(-0.14, 0.14)
        tier = i % 3
        flen = rng.uniform(2.1, 2.75)
        fwidth = 0.95
        pitch_start = 0.55 if tier == 0 else (0.18 if tier == 1 else -0.15)
        ca, sa = math.cos(az), math.sin(az)
        fwd = Vector((ca, sa, 0.0))
        side = Vector((-sa, ca, 0.0))
        steps = 4
        prev_ring = None
        for s in range(steps + 1):
            t = s / float(steps)
            dist = flen * t
            z_arch = math.sin(t * math.pi * 0.72) * (0.65 + pitch_start * 0.7) - (t * t) * (0.95 - pitch_start * 0.45)
            center = crown + fwd * dist + Vector((0, 0, z_arch))
            hw = fwidth * 0.5 * (0.45 + 0.55 * math.sin(max(0.08, t) * math.pi))
            v_l = fbm.verts.new(center - side * hw - Vector((0, 0, hw * 0.18)))
            v_m = fbm.verts.new(center)
            v_r = fbm.verts.new(center + side * hw - Vector((0, 0, hw * 0.18)))
            ring = (v_l, v_m, v_r, t)
            if prev_ring is not None:
                pl, pm, pr, pt = prev_ring
                for verts_q, uvs_q in (
                    ([pl, pm, v_m, v_l], [(0.0, pt), (0.5, pt), (0.5, t), (0.0, t)]),
                    ([pm, pr, v_r, v_m], [(0.5, pt), (1.0, pt), (1.0, t), (0.5, t)]),
                ):
                    f = fbm.faces.new(verts_q)
                    for loop, uv in zip(f.loops, uvs_q):
                        loop[uv_layer].uv = uv
            prev_ring = ring

    frond_obj = add_mesh_object(f"{name}_Fronds", fbm, mat=frond_mat, col=col, smooth=True)
    frond_obj.location = base
    return [trunk_obj, frond_obj]


# -----------------------------------------------------------------------------
# GLB Exporter & Size/Material/Triangle Auditor
# -----------------------------------------------------------------------------

def export_and_audit_glb(out_path: str, max_mb: float = 2.5) -> dict:
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    tri_count = 0
    mesh_count = 0
    missing_mat_objs = []
    for obj in bpy.context.scene.objects:
        if obj.type in ("MESH", "EMPTY"):
            obj.select_set(True)
        if obj.type == "MESH":
            mesh_count += 1
            if len(obj.data.materials) == 0 or any(m is None for m in obj.data.materials):
                missing_mat_objs.append(obj.name)
            obj.data.calc_loop_triangles()
            tri_count += len(obj.data.loop_triangles)

    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_draco_mesh_compression_enable=False,
        export_yup=True,
    )
    size_bytes = os.path.getsize(out_path)
    size_mb = size_bytes / (1024.0 * 1024.0)
    print(
        f"[GLB AUDIT] {os.path.basename(out_path)} | {size_mb:.2f} MB ({size_bytes} B) "
        f"| meshes={mesh_count} | tris={tri_count} | missing_mats={len(missing_mat_objs)}"
    )
    if missing_mat_objs:
        raise RuntimeError(f"Missing materials on objects: {missing_mat_objs}")
    if size_mb > max_mb:
        raise RuntimeError(f"GLB exceeds {max_mb:.2f} MB cap: {size_mb:.2f} MB -> {out_path}")
    return {
        "path": out_path,
        "size_bytes": size_bytes,
        "size_mb": round(size_mb, 3),
        "meshes": mesh_count,
        "tris": tri_count,
    }
