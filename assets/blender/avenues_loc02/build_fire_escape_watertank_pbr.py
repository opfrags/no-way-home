#!/usr/bin/env python3
"""
High-Detail Photorealistic Exterior Zigzag Steel Fire Escape + Rooftop 5000L JoJo Water Tank
with Welded Steel Stand, Galvanized Pipework, Flanges, Brass Gate Valve & Booster Pump Box.
Uses real CC0 Poly Haven PBR texture sets cached locally and embedded into GLB.
"""

import argparse
import json
import math
import os
import sys
import urllib.request

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

WORKSPACE = "/working_dir/c_d12f22d88898ab91"
DEFAULT_OUT = os.path.join(
    WORKSPACE, "artifacts/file_generation/ttl=63d/output/models/avenues_fire_escape_tank.glb"
)
DEFAULT_PREVIEW = os.path.join(
    WORKSPACE, "artifacts/file_generation/ttl=63d/intermediate/preview_hq_fire_escape_tank.png"
)
CACHE_DIR = os.path.join(
    WORKSPACE, "artifacts/file_generation/ttl=63d/intermediate/pbr_cache_a1"
)
USER_AGENT = (
    "Mozilla/5.0 (compatible; Google-Agent; "
    "+https://developers.google.com/crawling/docs/crawlers-fetchers/google-agent)"
)

POLYHAVEN_ASSETS = [
    "metal_plate_02",
    "metal_grate_rusty",
    "chipped_concrete",
    "metal_plate",
    "corrugated_iron",
]


def parse_args():
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    parser = argparse.ArgumentParser(description="Build Fire Escape & JoJo Water Tank PBR GLB")
    parser.add_argument("--out", default=DEFAULT_OUT, help="Output .glb path")
    parser.add_argument("--preview", default=DEFAULT_PREVIEW, help="Preview .png path")
    parser.add_argument("--samples", type=int, default=56, help="Cycles samples")
    return parser.parse_args(argv)


def http_get_bytes(url: str) -> bytes:
    import subprocess, time
    last_err = None
    for attempt in range(5):
        try:
            res = subprocess.run(
                [
                    "curl", "-fsSL", "--retry", "3", "--retry-delay", "1",
                    "--connect-timeout", "20", "--max-time", "60",
                    "-H", f"User-Agent: {USER_AGENT}",
                    url,
                ],
                capture_output=True,
                check=True,
            )
            if res.stdout:
                return res.stdout
        except Exception as e:
            last_err = e
        try:
            req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
            with urllib.request.urlopen(req, timeout=45) as resp:
                return resp.read()
        except Exception as e:
            last_err = e
        time.sleep(1.5 * (attempt + 1))
    raise RuntimeError(f"Failed to download {url}: {last_err}")


def ensure_polyhaven_pbr(asset_id: str, res: str = "1k") -> dict:
    """Download and cache Poly Haven CC0 PBR maps (Diffuse, nor_gl, Rough, AO, Metal)."""
    asset_dir = os.path.join(CACHE_DIR, asset_id)
    os.makedirs(asset_dir, exist_ok=True)
    meta_path = os.path.join(asset_dir, "files_meta.json")

    if os.path.exists(meta_path):
        with open(meta_path, "r", encoding="utf-8") as f:
            data = json.load(f)
    else:
        raw = http_get_bytes(f"https://api.polyhaven.com/files/{asset_id}")
        data = json.loads(raw.decode("utf-8"))
        with open(meta_path, "w", encoding="utf-8") as f:
            json.dump(data, f)

    paths = {}
    for map_key in ("Diffuse", "nor_gl", "Rough", "AO", "Metal"):
        if map_key not in data or not isinstance(data[map_key], dict):
            continue
        res_block = data[map_key].get(res)
        if not res_block:
            continue
        fmt = "jpg" if "jpg" in res_block else ("png" if "png" in res_block else None)
        if not fmt:
            continue
        file_url = res_block[fmt]["url"]
        local_path = os.path.join(asset_dir, f"{asset_id}_{map_key}_{res}.{fmt}")
        if not os.path.exists(local_path) or os.path.getsize(local_path) < 1024:
            blob = http_get_bytes(file_url)
            with open(local_path, "wb") as f:
                f.write(blob)
        paths[map_key] = local_path
    return paths


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def load_image(path: str, colorspace: str = "sRGB"):
    img = bpy.data.images.load(path, check_existing=True)
    try:
        img.colorspace_settings.name = colorspace
    except Exception:
        pass
    return img


def make_pbr_material(
    name: str,
    asset_id: str,
    uv_scale=(1.0, 1.0, 1.0),
    normal_strength: float = 1.0,
    roughness_mult: float = 1.0,
    metallic_override=None,
):
    paths = ensure_polyhaven_pbr(asset_id, "1k")
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (600, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (250, 0)
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tex_coord = nt.nodes.new("ShaderNodeTexCoord")
    tex_coord.location = (-800, 0)
    mapping = nt.nodes.new("ShaderNodeMapping")
    mapping.location = (-600, 0)
    mapping.inputs["Scale"].default_value = uv_scale
    nt.links.new(tex_coord.outputs["UV"], mapping.inputs["Vector"])

    if "Diffuse" in paths:
        tex_diff = nt.nodes.new("ShaderNodeTexImage")
        tex_diff.location = (-300, 260)
        tex_diff.image = load_image(paths["Diffuse"], "sRGB")
        nt.links.new(mapping.outputs["Vector"], tex_diff.inputs["Vector"])
        nt.links.new(tex_diff.outputs["Color"], bsdf.inputs["Base Color"])

    if "Rough" in paths:
        tex_rough = nt.nodes.new("ShaderNodeTexImage")
        tex_rough.location = (-300, -20)
        tex_rough.image = load_image(paths["Rough"], "Non-Color")
        nt.links.new(mapping.outputs["Vector"], tex_rough.inputs["Vector"])
        if abs(roughness_mult - 1.0) > 1e-3:
            math_r = nt.nodes.new("ShaderNodeMath")
            math_r.operation = "MULTIPLY"
            math_r.use_clamp = True
            math_r.inputs[1].default_value = roughness_mult
            math_r.location = (0, -20)
            nt.links.new(tex_rough.outputs["Color"], math_r.inputs[0])
            nt.links.new(math_r.outputs["Value"], bsdf.inputs["Roughness"])
        else:
            nt.links.new(tex_rough.outputs["Color"], bsdf.inputs["Roughness"])

    if metallic_override is not None:
        bsdf.inputs["Metallic"].default_value = metallic_override
    elif "Metal" in paths:
        tex_metal = nt.nodes.new("ShaderNodeTexImage")
        tex_metal.location = (-300, -260)
        tex_metal.image = load_image(paths["Metal"], "Non-Color")
        nt.links.new(mapping.outputs["Vector"], tex_metal.inputs["Vector"])
        nt.links.new(tex_metal.outputs["Color"], bsdf.inputs["Metallic"])

    if "nor_gl" in paths:
        tex_nor = nt.nodes.new("ShaderNodeTexImage")
        tex_nor.location = (-300, -520)
        tex_nor.image = load_image(paths["nor_gl"], "Non-Color")
        nt.links.new(mapping.outputs["Vector"], tex_nor.inputs["Vector"])
        nor_map = nt.nodes.new("ShaderNodeNormalMap")
        nor_map.location = (0, -520)
        nor_map.inputs["Strength"].default_value = normal_strength
        nt.links.new(tex_nor.outputs["Color"], nor_map.inputs["Color"])
        nt.links.new(nor_map.outputs["Normal"], bsdf.inputs["Normal"])

    return mat


def make_jojo_hdpe_material():
    """Dark-green 5000L JoJo polyethylene material with subtle specular sheen and micro-noise bump."""
    mat = bpy.data.materials.new(name="JoJoDarkGreenHDPE")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (550, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (220, 0)
    bsdf.inputs["Base Color"].default_value = (0.042, 0.142, 0.068, 1.0)
    bsdf.inputs["Metallic"].default_value = 0.0
    bsdf.inputs["Roughness"].default_value = 0.34
    if "Specular" in bsdf.inputs:
        bsdf.inputs["Specular"].default_value = 0.62
    if "Clearcoat" in bsdf.inputs:
        bsdf.inputs["Clearcoat"].default_value = 0.25
        bsdf.inputs["Clearcoat Roughness"].default_value = 0.24
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    # Fine micro-noise bump for molded HDPE texture
    tc = nt.nodes.new("ShaderNodeTexCoord")
    tc.location = (-550, -200)
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.location = (-320, -200)
    noise.inputs["Scale"].default_value = 95.0
    noise.inputs["Detail"].default_value = 6.0
    noise.inputs["Roughness"].default_value = 0.6
    bump = nt.nodes.new("ShaderNodeBump")
    bump.location = (-60, -200)
    bump.inputs["Strength"].default_value = 0.08
    bump.inputs["Distance"].default_value = 0.002
    nt.links.new(tc.outputs["Object"], noise.inputs["Vector"])
    nt.links.new(noise.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def make_simple_pbr(name, color, metallic=0.0, roughness=0.4, specular=0.5):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = color
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if "Specular" in bsdf.inputs:
        bsdf.inputs["Specular"].default_value = specular
    return mat


def box_uv_project_bmesh(bm, scale=0.5):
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


class MeshBuilder:
    def __init__(self):
        self.bms = {}
        self.mats = {}

    def get_bm(self, mat):
        if mat.name not in self.bms:
            self.bms[mat.name] = bmesh.new()
            self.mats[mat.name] = mat
        return self.bms[mat.name]

    def _merge(self, mat, tmp):
        target = self.get_bm(mat)
        me = bpy.data.meshes.new("_tmp_merge")
        tmp.to_mesh(me)
        tmp.free()
        target.from_mesh(me)
        bpy.data.meshes.remove(me)

    def box(self, mat, center, size, bevel=0.0, segments=2, rot_euler=None):
        tmp = bmesh.new()
        sx, sy, sz = size
        bmesh.ops.create_cube(tmp, size=1.0, matrix=Matrix.Diagonal((sx, sy, sz, 1.0)))
        if bevel > 0.0:
            bmesh.ops.bevel(
                tmp,
                geom=list(tmp.edges),
                offset=min(bevel, min(sx, sy, sz) * 0.30),
                segments=segments,
                affect="EDGES",
                clamp_overlap=True,
            )
        xf = Matrix.Translation(Vector(center))
        if rot_euler is not None:
            xf = xf @ Euler(rot_euler, "XYZ").to_matrix().to_4x4()
        bmesh.ops.transform(tmp, matrix=xf, verts=tmp.verts)
        self._merge(mat, tmp)

    def cylinder(self, mat, center, radius, depth, segs=24, rot_euler=None, smooth=True):
        tmp = bmesh.new()
        bmesh.ops.create_cone(
            tmp,
            cap_ends=True,
            cap_tris=False,
            segments=segs,
            radius1=radius,
            radius2=radius,
            depth=depth,
        )
        if smooth:
            for f in tmp.faces:
                f.smooth = True
        xf = Matrix.Translation(Vector(center))
        if rot_euler is not None:
            xf = xf @ Euler(rot_euler, "XYZ").to_matrix().to_4x4()
        bmesh.ops.transform(tmp, matrix=xf, verts=tmp.verts)
        self._merge(mat, tmp)

    def strut(self, mat, p0, p1, radius=0.02, segs=16, is_box=False, box_size=(0.04, 0.04)):
        """Connect two 3D points with a smooth cylinder or beveled steel bar."""
        v0 = Vector(p0)
        v1 = Vector(p1)
        diff = v1 - v0
        length = diff.length
        if length < 1e-4:
            return
        mid = 0.5 * (v0 + v1)
        rot_q = Vector((0.0, 0.0, 1.0)).rotation_difference(diff.normalized())
        if is_box:
            self.box(mat, mid, (box_size[0], box_size[1], length), bevel=min(box_size) * 0.12, rot_euler=rot_q.to_euler())
        else:
            self.cylinder(mat, mid, radius, length, segs=segs, rot_euler=rot_q.to_euler(), smooth=True)

    def c_channel_beam(self, mat, p0, p1, height=0.18, flange_w=0.065, thick=0.012, open_dir=Vector((0, 1, 0))):
        """Build a true 3-part beveled steel C-channel between p0 and p1."""
        v0 = Vector(p0)
        v1 = Vector(p1)
        diff = v1 - v0
        length = diff.length
        if length < 1e-4:
            return
        axis_x = diff.normalized()
        axis_y = open_dir.normalized()
        axis_z = axis_x.cross(axis_y).normalized()
        axis_y = axis_z.cross(axis_x).normalized()
        rot_m = Matrix((axis_x, axis_y, axis_z)).transposed().to_4x4()
        mid = 0.5 * (v0 + v1)
        xf = Matrix.Translation(mid) @ rot_m

        # Build web + top flange + bottom flange in local space
        parts = [
            ((0.0, -flange_w * 0.5 + thick * 0.5, 0.0), (length, thick, height)),  # web
            ((0.0, 0.0, height * 0.5 - thick * 0.5), (length, flange_w, thick)),  # top flange
            ((0.0, 0.0, -height * 0.5 + thick * 0.5), (length, flange_w, thick)),  # bottom flange
        ]
        for lc, ls in parts:
            tmp = bmesh.new()
            bmesh.ops.create_cube(tmp, size=1.0, matrix=Matrix.Diagonal((ls[0], ls[1], ls[2], 1.0)))
            bmesh.ops.bevel(tmp, geom=list(tmp.edges), offset=0.0025, segments=2, affect="EDGES", clamp_overlap=True)
            bmesh.ops.transform(tmp, matrix=xf @ Matrix.Translation(Vector(lc)), verts=tmp.verts)
            self._merge(mat, tmp)

    def pipe_elbow_90(self, mat, corner, dir_in, dir_out, bend_r=0.10, pipe_r=0.032, arc_segs=14, ring_segs=20):
        """Build a smooth 90-degree bent pipe elbow around a corner point."""
        d_in = Vector(dir_in).normalized()   # direction entering the corner
        d_out = Vector(dir_out).normalized()  # direction leaving the corner
        c = Vector(corner)
        p_start = c - d_in * bend_r
        p_end = c + d_out * bend_r
        arc_center = p_start + d_out * bend_r

        tmp = bmesh.new()
        rings = []
        for i in range(arc_segs + 1):
            ang = (math.pi * 0.5) * (i / arc_segs)
            radial = (-d_out) * math.cos(ang) + d_in * math.sin(ang)
            tangent = d_in * math.cos(ang) + d_out * math.sin(ang)
            binorm = radial.cross(tangent).normalized()
            pt = arc_center + radial * bend_r
            ring = []
            for j in range(ring_segs):
                theta = (2.0 * math.pi * j) / ring_segs
                off = (radial * math.cos(theta) + binorm * math.sin(theta)) * pipe_r
                ring.append(tmp.verts.new(pt + off))
            rings.append(ring)

        for i in range(arc_segs):
            for j in range(ring_segs):
                jn = (j + 1) % ring_segs
                f = tmp.faces.new((rings[i][j], rings[i][jn], rings[i + 1][jn], rings[i + 1][j]))
                f.smooth = True
        bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
        self._merge(mat, tmp)
        return p_start, p_end

    def pipe_flange(self, mat, bolt_mat, pos, axis_dir, pipe_r=0.032):
        """Build a bolted circular steel pipe flange with 6 hex bolts."""
        d = Vector(axis_dir).normalized()
        rot_q = Vector((0.0, 0.0, 1.0)).rotation_difference(d)
        flange_r = pipe_r * 2.15
        self.cylinder(mat, pos, flange_r, 0.022, segs=24, rot_euler=rot_q.to_euler())
        # 6 bolts around bolt circle
        perp1 = d.orthogonal().normalized()
        perp2 = d.cross(perp1).normalized()
        bc_r = pipe_r * 1.62
        for k in range(6):
            ang = (2.0 * math.pi * k) / 6.0
            bp = Vector(pos) + (perp1 * math.cos(ang) + perp2 * math.sin(ang)) * bc_r
            self.cylinder(bolt_mat, bp, 0.007, 0.036, segs=6, rot_euler=rot_q.to_euler(), smooth=False)

    def helix_spring(self, mat, base_pos, radius=0.032, wire_r=0.0055, height=0.42, turns=10, segs_per_turn=14):
        """Build a real 3D coiled helical steel spring for the drop-down ladder mechanism."""
        tmp = bmesh.new()
        total_steps = turns * segs_per_turn
        ring_segs = 8
        rings = []
        bp = Vector(base_pos)
        for i in range(total_steps + 1):
            t = i / total_steps
            ang = t * turns * 2.0 * math.pi
            pt = bp + Vector((radius * math.cos(ang), radius * math.sin(ang), t * height))
            tang = Vector((-radius * math.sin(ang), radius * math.cos(ang), height / (turns * 2.0 * math.pi))).normalized()
            norm = Vector((math.cos(ang), math.sin(ang), 0.0)).normalized()
            binorm = tang.cross(norm).normalized()
            ring = []
            for j in range(ring_segs):
                th = (2.0 * math.pi * j) / ring_segs
                ring.append(tmp.verts.new(pt + (norm * math.cos(th) + binorm * math.sin(th)) * wire_r))
            rings.append(ring)
        for i in range(total_steps):
            for j in range(ring_segs):
                jn = (j + 1) % ring_segs
                f = tmp.faces.new((rings[i][j], rings[i][jn], rings[i + 1][jn], rings[i + 1][j]))
                f.smooth = True
        bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
        self._merge(mat, tmp)

    def revolved_profile(self, mat, center, profile_rz, segs=64):
        """Revolve a list of (radius, z) points into a smooth high-segment 3D lathe mesh."""
        tmp = bmesh.new()
        cx, cy, cz = center
        rings = []
        for r, z in profile_rz:
            if r <= 1e-4:
                rings.append([tmp.verts.new((cx, cy, cz + z))])
            else:
                ring = []
                for s in range(segs):
                    ang = (2.0 * math.pi * s) / segs
                    ring.append(tmp.verts.new((cx + r * math.cos(ang), cy + r * math.sin(ang), cz + z)))
                rings.append(ring)

        for i in range(len(rings) - 1):
            r0 = rings[i]
            r1 = rings[i + 1]
            if len(r0) == 1 and len(r1) > 1:
                for s in range(segs):
                    sn = (s + 1) % segs
                    f = tmp.faces.new((r0[0], r1[sn], r1[s]))
                    f.smooth = True
            elif len(r0) > 1 and len(r1) == 1:
                for s in range(segs):
                    sn = (s + 1) % segs
                    f = tmp.faces.new((r0[s], r0[sn], r1[0]))
                    f.smooth = True
            elif len(r0) > 1 and len(r1) > 1:
                for s in range(segs):
                    sn = (s + 1) % segs
                    f = tmp.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
                    f.smooth = True

        bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
        self._merge(mat, tmp)

    def finalize_objects(self, collection, uv_scales=None):
        uv_scales = uv_scales or {}
        created = []
        total_v = 0
        total_f = 0
        for mat_name, bm in self.bms.items():
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            box_uv_project_bmesh(bm, scale=uv_scales.get(mat_name, 0.7))
            me = bpy.data.meshes.new(f"FireEscapeTank_{mat_name}")
            bm.to_mesh(me)
            bm.free()
            me.materials.append(self.mats[mat_name])
            me.use_auto_smooth = True
            me.auto_smooth_angle = math.radians(42.0)
            obj = bpy.data.objects.new(f"FireEscapeTank_{mat_name}", me)
            collection.objects.link(obj)
            created.append(obj)
            total_v += len(me.vertices)
            total_f += len(me.polygons)
        return created, total_v, total_f


def build_jojo_5000l_tank(mb: MeshBuilder, mats: dict, cx: float, cy: float, z_base: float):
    """Build a smooth 64-segment ribbed dark-green 5000L JoJo polyethylene water tank."""
    R = 0.94  # 1.88m diameter (authentic 5000L JoJo tank)
    H_body = 1.86
    # Profile (radius, local_z) with 6 deeply sculpted beveled horizontal reinforcement ribs + domed top shoulder
    profile = [
        (0.0, 0.0),
        (R * 0.97, 0.0),
        (R * 1.01, 0.03),
        (R * 1.01, 0.08),
        (R * 0.985, 0.11),
    ]
    # 6 horizontal reinforcement ribs
    rib_zs = [0.28, 0.56, 0.84, 1.12, 1.40, 1.68]
    for rz in rib_zs:
        profile.extend([
            (R * 0.985, rz - 0.065),
            (R * 1.032, rz - 0.030),
            (R * 1.038, rz),
            (R * 1.032, rz + 0.030),
            (R * 0.985, rz + 0.065),
        ])
    # Domed top shoulder transitioning to upper flat crown
    profile.extend([
        (R * 0.985, H_body),
        (R * 0.94, H_body + 0.09),
        (R * 0.84, H_body + 0.19),
        (R * 0.68, H_body + 0.28),
        (R * 0.48, H_body + 0.34),
        (R * 0.28, H_body + 0.365),
        (0.0, H_body + 0.37),
    ])
    mb.revolved_profile(mats["jojo"], (cx, cy, z_base), profile, segs=64)

    # Molded threaded manhole collar & screw-on lid (offset slightly forward on crown)
    lid_x, lid_y, lid_z = cx, cy - 0.22, z_base + H_body + 0.35
    lid_profile = [
        (0.24, -0.02),
        (0.24, 0.06),
        (0.265, 0.065),
        (0.265, 0.115),
        (0.245, 0.135),
        (0.0, 0.140),
    ]
    mb.revolved_profile(mats["jojo_lid"], (lid_x, lid_y, lid_z), lid_profile, segs=48)
    # 8 molded grip lugs around the screw-on lid
    for k in range(8):
        ang = (2.0 * math.pi * k) / 8.0
        lx = lid_x + 0.255 * math.cos(ang)
        ly = lid_y + 0.255 * math.sin(ang)
        mb.box(
            mats["jojo_lid"],
            (lx, ly, lid_z + 0.095),
            (0.032, 0.024, 0.055),
            bevel=0.005,
            rot_euler=(0.0, 0.0, ang),
        )

    # Molded bulkhead bosses (lower outlet, upper inlet, overflow)
    mb.cylinder(mats["jojo_lid"], (cx - R + 0.02, cy, z_base + 0.19), 0.068, 0.08, segs=24, rot_euler=(0.0, math.radians(90.0), 0.0))
    mb.cylinder(mats["jojo_lid"], (cx + R - 0.02, cy - 0.18, z_base + H_body - 0.06), 0.058, 0.08, segs=24, rot_euler=(0.0, math.radians(90.0), 0.0))
    mb.cylinder(mats["jojo_lid"], (cx + R - 0.02, cy + 0.22, z_base + H_body - 0.12), 0.052, 0.08, segs=24, rot_euler=(0.0, math.radians(90.0), 0.0))


def build_brass_gate_valve(mb: MeshBuilder, mats: dict, pos, axis_dir=Vector((1, 0, 0))):
    """Build a detailed brass gate valve with hexagonal body, bonnet, stem & spoked red handwheel."""
    p = Vector(pos)
    d = axis_dir.normalized()
    rot_q = Vector((0.0, 0.0, 1.0)).rotation_difference(d)
    # Hexagonal brass valve body & union collars
    mb.cylinder(mats["brass"], p, 0.052, 0.13, segs=6, rot_euler=rot_q.to_euler(), smooth=False)
    mb.cylinder(mats["brass"], p - d * 0.075, 0.046, 0.032, segs=6, rot_euler=rot_q.to_euler(), smooth=False)
    mb.cylinder(mats["brass"], p + d * 0.075, 0.046, 0.032, segs=6, rot_euler=rot_q.to_euler(), smooth=False)
    # Vertical brass bonnet & threaded stem
    mb.cylinder(mats["brass"], p + Vector((0, 0, 0.065)), 0.034, 0.09, segs=16)
    mb.cylinder(mats["brass"], p + Vector((0, 0, 0.12)), 0.024, 0.04, segs=6, smooth=False)
    mb.cylinder(mats["brass"], p + Vector((0, 0, 0.165)), 0.011, 0.08, segs=14)
    # Spoked red cast-iron handwheel
    wz = p.z + 0.205
    wheel_r = 0.085
    ring_segs = 20
    for i in range(ring_segs):
        a0 = (2.0 * math.pi * i) / ring_segs
        a1 = (2.0 * math.pi * (i + 1)) / ring_segs
        q0 = Vector((p.x + wheel_r * math.cos(a0), p.y + wheel_r * math.sin(a0), wz))
        q1 = Vector((p.x + wheel_r * math.cos(a1), p.y + wheel_r * math.sin(a1), wz))
        mb.strut(mats["valve_red"], q0, q1, radius=0.011, segs=10)
    for sp in range(4):
        ang = sp * math.pi * 0.5
        mb.strut(
            mats["valve_red"],
            (p.x, p.y, wz),
            (p.x + wheel_r * math.cos(ang), p.y + wheel_r * math.sin(ang), wz),
            radius=0.008,
            segs=8,
        )
    mb.cylinder(mats["brass"], (p.x, p.y, wz + 0.012), 0.016, 0.018, segs=6, smooth=False)


def build_booster_pump_box(mb: MeshBuilder, mats: dict, x: float, y: float, z_slab: float):
    """Build a detailed rooftop booster pump enclosure box with rain hood, louvers, pressure vessel & gauge."""
    # Concrete mounting plinth
    mb.box(mats["concrete"], (x, y, z_slab + 0.05), (0.86, 0.68, 0.10), bevel=0.01)
    zb = z_slab + 0.10
    # Weatherproof steel pump cabinet
    mb.box(mats["corrugated"], (x, y, zb + 0.34), (0.74, 0.56, 0.68), bevel=0.014)
    # Sloped overhanging rain hood roof
    mb.box(
        mats["steel"],
        (x, y - 0.02, zb + 0.70),
        (0.82, 0.66, 0.04),
        bevel=0.008,
        rot_euler=(math.radians(-6.0), 0.0, 0.0),
    )
    # Front access door frame, hinges & latch handle
    mb.box(mats["steel"], (x, y - 0.29, zb + 0.34), (0.62, 0.025, 0.56), bevel=0.006)
    for hz in (zb + 0.18, zb + 0.50):
        mb.cylinder(mats["steel"], (x - 0.31, y - 0.30, hz), 0.012, 0.055, segs=10)
    mb.box(mats["galv_pipe"], (x + 0.24, y - 0.315, zb + 0.34), (0.025, 0.03, 0.11), bevel=0.004)
    # Side cooling louver slats
    for li in range(5):
        lz = zb + 0.18 + li * 0.075
        mb.box(
            mats["steel"],
            (x - 0.375, y, lz),
            (0.024, 0.36, 0.032),
            bevel=0.003,
            rot_euler=(0.0, math.radians(-22.0), 0.0),
        )
    # Adjacent horizontal red/blue hydro-pneumatic pressure tank + pressure gauge
    mb.cylinder(
        mats["valve_red"],
        (x, y + 0.44, zb + 0.18),
        0.145,
        0.46,
        segs=28,
        rot_euler=(0.0, math.radians(90.0), 0.0),
    )
    # Pressure gauge dial on top manifold
    mb.cylinder(mats["brass"], (x + 0.18, y + 0.18, zb + 0.78), 0.012, 0.12, segs=12)
    mb.cylinder(
        mats["galv_pipe"],
        (x + 0.18, y + 0.18, zb + 0.86),
        0.048,
        0.026,
        segs=20,
        rot_euler=(math.radians(90.0), 0.0, 0.0),
    )


def build_fire_escape_and_tank():
    mats = {
        "steel": make_pbr_material(
            "StructuralFireEscapeSteel",
            "metal_plate_02",
            uv_scale=(1.4, 1.4, 1.4),
            normal_strength=1.0,
            roughness_mult=0.88,
            metallic_override=0.85,
        ),
        "grate": make_pbr_material(
            "PerforatedRustyGrate",
            "metal_grate_rusty",
            uv_scale=(2.2, 2.2, 2.2),
            normal_strength=1.25,
            metallic_override=0.78,
        ),
        "concrete": make_pbr_material(
            "RooftopChippedConcrete",
            "chipped_concrete",
            uv_scale=(0.8, 0.8, 0.8),
            normal_strength=1.05,
        ),
        "galv_pipe": make_pbr_material(
            "GalvanizedZincPipe",
            "metal_plate",
            uv_scale=(1.8, 1.8, 1.8),
            normal_strength=0.85,
            roughness_mult=0.78,
            metallic_override=0.88,
        ),
        "corrugated": make_pbr_material(
            "PumpBoxSheetMetal",
            "corrugated_iron",
            uv_scale=(1.6, 1.6, 1.6),
            normal_strength=1.0,
            metallic_override=0.78,
        ),
        "jojo": make_jojo_hdpe_material(),
        "jojo_lid": make_simple_pbr("JoJoBlackManholeLid", (0.05, 0.06, 0.055, 1.0), metallic=0.0, roughness=0.38, specular=0.55),
        "brass": make_simple_pbr("TarnishedBrassValve", (0.76, 0.56, 0.21, 1.0), metallic=0.92, roughness=0.28),
        "valve_red": make_simple_pbr("CastIronValveRed", (0.62, 0.08, 0.06, 1.0), metallic=0.32, roughness=0.36),
    }

    mb = MeshBuilder()

    # =========================================================================
    # 1. EXTERIOR ZIGZAG STEEL FIRE ESCAPE (Landings at 3.2, 6.4, 9.6, 12.8m)
    # =========================================================================
    landing_zs = [3.2, 6.4, 9.6, 12.8]
    land_w = 3.80   # X: -1.90 to +1.90
    land_d = 1.28   # Y: 0.0 (wall plane) to -1.28 (outer edge)
    rail_h = 1.06

    for li, lz in enumerate(landing_zs):
        # Perimeter C-channel steel frame (front, back, left, right)
        mb.c_channel_beam(mats["steel"], (-land_w * 0.5, -land_d, lz - 0.09), (land_w * 0.5, -land_d, lz - 0.09), height=0.18, flange_w=0.065, open_dir=Vector((0, 1, 0)))
        mb.c_channel_beam(mats["steel"], (-land_w * 0.5, -0.04, lz - 0.09), (land_w * 0.5, -0.04, lz - 0.09), height=0.18, flange_w=0.065, open_dir=Vector((0, -1, 0)))
        mb.c_channel_beam(mats["steel"], (-land_w * 0.5, -0.04, lz - 0.09), (-land_w * 0.5, -land_d, lz - 0.09), height=0.18, flange_w=0.065, open_dir=Vector((1, 0, 0)))
        mb.c_channel_beam(mats["steel"], (land_w * 0.5, -0.04, lz - 0.09), (land_w * 0.5, -land_d, lz - 0.09), height=0.18, flange_w=0.065, open_dir=Vector((-1, 0, 0)))

        # Cross-joist support bars under grate deck
        for jx in (-1.25, -0.60, 0.0, 0.60, 1.25):
            mb.box(mats["steel"], (jx, -land_d * 0.5, lz - 0.09), (0.045, land_d - 0.08, 0.11), bevel=0.004)

        # Perforated steel grate landing deck
        mb.box(mats["grate"], (0.0, -land_d * 0.5, lz - 0.015), (land_w - 0.08, land_d - 0.08, 0.032), bevel=0.003)

        # 3 Diagonal Wall Corbel Brackets under each landing (with bolted wall plates & gussets)
        for bx in (-1.65, 0.0, 1.65):
            # Vertical wall-mount steel plate + 4 anchor bolt heads
            mb.box(mats["steel"], (bx, -0.015, lz - 0.58), (0.18, 0.025, 1.24), bevel=0.005)
            for bdz in (-0.48, -0.16, 0.16, 0.48):
                for bdx in (-0.055, 0.055):
                    mb.cylinder(mats["galv_pipe"], (bx + bdx, -0.035, lz - 0.58 + bdz), 0.012, 0.025, segs=6, rot_euler=(math.radians(90.0), 0.0, 0.0), smooth=False)
            # Diagonal 45-degree knee brace strut
            mb.strut(mats["steel"], (bx, -0.04, lz - 1.12), (bx, -land_d + 0.06, lz - 0.14), is_box=True, box_size=(0.075, 0.075))
            # Triangular gusset plate at bottom & outer joints
            mb.box(mats["steel"], (bx, -0.12, lz - 0.98), (0.02, 0.22, 0.22), bevel=0.003)
            mb.box(mats["steel"], (bx, -land_d + 0.18, lz - 0.22), (0.02, 0.22, 0.20), bevel=0.003)

        # Landing Perimeter Tubular Handrails, Mid-Rails, Toe-Kick & Stanchion Posts
        # Front guardrail (Y = -land_d)
        mb.strut(mats["steel"], (-land_w * 0.5, -land_d, lz + rail_h), (land_w * 0.5, -land_d, lz + rail_h), radius=0.022)
        mb.strut(mats["steel"], (-land_w * 0.5, -land_d, lz + rail_h * 0.52), (land_w * 0.5, -land_d, lz + rail_h * 0.52), radius=0.015)
        mb.box(mats["steel"], (0.0, -land_d, lz + 0.06), (land_w, 0.016, 0.11), bevel=0.003)
        for px in (-1.90, -0.95, 0.0, 0.95, 1.90):
            mb.strut(mats["steel"], (px, -land_d, lz - 0.08), (px, -land_d, lz + rail_h), radius=0.020)
            mb.box(mats["steel"], (px, -land_d, lz + 0.005), (0.08, 0.08, 0.018), bevel=0.003)

        # Side guardrails (left & right ends of landing)
        for sx in (-land_w * 0.5, land_w * 0.5):
            mb.strut(mats["steel"], (sx, -land_d, lz + rail_h), (sx, -0.05, lz + rail_h), radius=0.022)
            mb.strut(mats["steel"], (sx, -land_d, lz + rail_h * 0.52), (sx, -0.05, lz + rail_h * 0.52), radius=0.015)
            mb.strut(mats["steel"], (sx, -0.05, lz - 0.08), (sx, -0.05, lz + rail_h), radius=0.020)
            mb.box(mats["steel"], (sx, -land_d * 0.5, lz + 0.06), (0.016, land_d, 0.11), bevel=0.003)

    # Zigzag Stair Flights connecting 3.2->6.4, 6.4->9.6, 9.6->12.8
    stair_w = 0.84
    stair_y_center = -land_d - stair_w * 0.5 - 0.04  # sits cleanly outside the landing front rail
    y_in = stair_y_center + stair_w * 0.5
    y_out = stair_y_center - stair_w * 0.5
    n_treads = 14

    for fi in range(3):
        z_bot = landing_zs[fi]
        z_top = landing_zs[fi + 1]
        # Alternate zigzag direction each story
        if fi % 2 == 0:
            x_bot, x_top = -1.45, 1.45
        else:
            x_bot, x_top = 1.45, -1.45

        # Twin beveled C-channel stair stringers
        for sy, odir in ((y_in, Vector((0, -1, 0))), (y_out, Vector((0, 1, 0)))):
            mb.c_channel_beam(
                mats["steel"],
                (x_bot, sy, z_bot - 0.06),
                (x_top, sy, z_top - 0.06),
                height=0.22,
                flange_w=0.065,
                open_dir=odir,
            )
            # Bolted end-connection gusset plates & rivets
            for gx, gz in ((x_bot, z_bot), (x_top, z_top)):
                mb.box(mats["steel"], (gx, sy, gz - 0.08), (0.18, 0.022, 0.22), bevel=0.003)
                for rx in (-0.05, 0.05):
                    for rz in (-0.06, 0.06):
                        mb.cylinder(mats["galv_pipe"], (gx + rx, sy - 0.02, gz - 0.08 + rz), 0.009, 0.032, segs=6, rot_euler=(math.radians(90.0), 0.0, 0.0), smooth=False)

        # 14 Individual Perforated Steel Grate Treads with front anti-slip nosing
        for ti in range(n_treads):
            t = (ti + 0.5) / n_treads
            tx = x_bot + (x_top - x_bot) * t
            tz = z_bot + (z_top - z_bot) * t
            mb.box(mats["grate"], (tx, stair_y_center, tz), (0.24, stair_w - 0.04, 0.030), bevel=0.004)
            # Front folded nosing strip
            nose_x = tx - (0.115 if x_top > x_bot else -0.115)
            mb.box(mats["steel"], (nose_x, stair_y_center, tz - 0.015), (0.016, stair_w - 0.03, 0.048), bevel=0.003)

        # Sloped Tubular Handrails, Mid-Rails & Stanchion Posts along both stringers
        for sy in (y_in, y_out):
            mb.strut(mats["steel"], (x_bot, sy, z_bot + rail_h), (x_top, sy, z_top + rail_h), radius=0.022)
            mb.strut(mats["steel"], (x_bot, sy, z_bot + rail_h * 0.52), (x_top, sy, z_top + rail_h * 0.52), radius=0.015)
            for pi in range(5):
                pt = pi / 4.0
                px = x_bot + (x_top - x_bot) * pt
                pz = z_bot + (z_top - z_bot) * pt
                mb.strut(mats["steel"], (px, sy, pz - 0.06), (px, sy, pz + rail_h), radius=0.018)

        # Support return brackets connecting stair landing entries back to main landing frame
        for sx_end, sz_end in ((x_bot, z_bot), (x_top, z_top)):
            mb.c_channel_beam(mats["steel"], (sx_end, -land_d, sz_end - 0.09), (sx_end, y_out, sz_end - 0.09), height=0.16, flange_w=0.055, open_dir=Vector((1, 0, 0)))

    # =========================================================================
    # 2. DROP-DOWN LOWER LADDER WITH SPRING-HOOK MECHANISM (Z = 0.45 to 3.2m)
    # =========================================================================
    lad_x = -1.35
    lad_y = -land_d - 0.14
    lad_w = 0.46
    lad_z0 = 0.48
    lad_z1 = 3.20
    # Twin vertical steel side rails + curved gooseneck top grab rails
    for dx in (-lad_w * 0.5, lad_w * 0.5):
        mb.box(mats["steel"], (lad_x + dx, lad_y, 0.5 * (lad_z0 + lad_z1)), (0.022, 0.055, lad_z1 - lad_z0), bevel=0.004)
        # Upper grab rail rising above 3.2m landing to 4.18m
        mb.strut(mats["steel"], (lad_x + dx, lad_y, lad_z1), (lad_x + dx, lad_y, lad_z1 + 0.96), radius=0.018)
        mb.strut(mats["steel"], (lad_x + dx, lad_y, lad_z1 + 0.96), (lad_x + dx, -land_d + 0.22, lad_z1 + 0.96), radius=0.018)
        mb.strut(mats["steel"], (lad_x + dx, -land_d + 0.22, lad_z1 + 0.96), (lad_x + dx, -land_d + 0.22, lad_z1), radius=0.018)
    # 10 cylindrical ladder rungs
    for ri in range(10):
        rz = lad_z0 + 0.16 + ri * 0.275
        mb.cylinder(mats["galv_pipe"], (lad_x, lad_y, rz), 0.014, lad_w, segs=14, rot_euler=(0.0, math.radians(90.0), 0.0))

    # Spring-hook drop mechanism (vertical guide track, coiled helical spring, release latch hook & lever)
    mech_x = lad_x + lad_w * 0.5 + 0.12
    mb.box(mats["steel"], (mech_x, lad_y + 0.06, 2.75), (0.045, 0.045, 1.55), bevel=0.005)
    mb.helix_spring(mats["galv_pipe"], (mech_x, lad_y, 2.35), radius=0.032, wire_r=0.0055, height=0.48, turns=11)
    # Release hook latch & pull lever arm
    mb.box(mats["valve_red"], (mech_x - 0.06, lad_y - 0.02, 2.92), (0.18, 0.024, 0.036), bevel=0.004, rot_euler=(0.0, math.radians(18.0), 0.0))
    mb.cylinder(mats["steel"], (mech_x, lad_y, 2.90), 0.026, 0.06, segs=16, rot_euler=(math.radians(90.0), 0.0, 0.0))
    mb.strut(mats["steel"], (mech_x, lad_y, 2.35), (lad_x + lad_w * 0.5, lad_y, 2.18), radius=0.012)

    # =========================================================================
    # 3. ROOFTOP CONCRETE SLAB (Z = 12.8m, Y = 0.0 to +4.2m, X = -2.3 to +2.3m)
    # =========================================================================
    roof_z = 12.80
    slab_w, slab_d, slab_t = 4.60, 4.20, 0.26
    mb.box(mats["concrete"], (0.0, slab_d * 0.5, roof_z - slab_t * 0.5), (slab_w, slab_d, slab_t), bevel=0.016)
    # Beveled perimeter concrete parapet curb along left, right & back edges
    curb_h = 0.34
    mb.box(mats["concrete"], (-slab_w * 0.5 + 0.12, slab_d * 0.5, roof_z + curb_h * 0.5), (0.24, slab_d, curb_h), bevel=0.014)
    mb.box(mats["concrete"], (slab_w * 0.5 - 0.12, slab_d * 0.5, roof_z + curb_h * 0.5), (0.24, slab_d, curb_h), bevel=0.014)
    mb.box(mats["concrete"], (0.0, slab_d - 0.12, roof_z + curb_h * 0.5), (slab_w, 0.24, curb_h), bevel=0.014)

    # =========================================================================
    # 4. HEAVY WELDED STEEL TANK STAND WITH CROSS-BRACING & GUSSET PLATES
    # =========================================================================
    stand_cx, stand_cy = 0.35, 2.25
    stand_hw = 1.04  # 2.08m x 2.08m footprint
    stand_h = 1.85
    z_plat = roof_z + stand_h

    leg_coords = [
        (stand_cx - stand_hw, stand_cy - stand_hw),
        (stand_cx + stand_hw, stand_cy - stand_hw),
        (stand_cx + stand_hw, stand_cy + stand_hw),
        (stand_cx - stand_hw, stand_cy + stand_hw),
    ]
    for lx, ly in leg_coords:
        # Raised concrete plinth pad
        mb.box(mats["concrete"], (lx, ly, roof_z + 0.06), (0.34, 0.34, 0.12), bevel=0.012)
        # Welded steel baseplate + 4 anchor bolts
        mb.box(mats["steel"], (lx, ly, roof_z + 0.135), (0.24, 0.24, 0.025), bevel=0.004)
        for bx in (-0.085, 0.085):
            for by in (-0.085, 0.085):
                mb.cylinder(mats["galv_pipe"], (lx + bx, ly + by, roof_z + 0.16), 0.011, 0.036, segs=6, smooth=False)
        # Heavy square-tube steel column (0.11m x 0.11m)
        mb.box(mats["steel"], (lx, ly, roof_z + 0.14 + (stand_h - 0.14) * 0.5), (0.11, 0.11, stand_h - 0.14), bevel=0.008)

    # Perimeter top C-channel beams + 5 parallel steel bearer joists supporting the tank base
    for i in range(4):
        p0 = leg_coords[i]
        p1 = leg_coords[(i + 1) % 4]
        mb.strut(mats["steel"], (p0[0], p0[1], z_plat - 0.07), (p1[0], p1[1], z_plat - 0.07), is_box=True, box_size=(0.09, 0.14))
        # Mid-height horizontal tie beam
        mb.strut(mats["steel"], (p0[0], p0[1], roof_z + 0.28), (p1[0], p1[1], roof_z + 0.28), is_box=True, box_size=(0.055, 0.055))
        # X-pattern diagonal cross-bracing on all 4 sides
        mb.strut(mats["steel"], (p0[0], p0[1], roof_z + 0.28), (p1[0], p1[1], z_plat - 0.12), is_box=True, box_size=(0.045, 0.045))
        mb.strut(mats["steel"], (p1[0], p1[1], roof_z + 0.28), (p0[0], p0[1], z_plat - 0.12), is_box=True, box_size=(0.045, 0.045))
        # Center gusset plate where X-braces intersect
        mx = 0.5 * (p0[0] + p1[0])
        my = 0.5 * (p0[1] + p1[1])
        mz = 0.5 * (roof_z + 0.28 + z_plat - 0.12)
        is_x_side = abs(p1[0] - p0[0]) > 0.1
        mb.box(mats["steel"], (mx, my, mz), (0.20, 0.022, 0.20) if is_x_side else (0.022, 0.20, 0.20), bevel=0.003)
        # Corner gusset plates at top & bottom of each brace
        for end_p in (p0, p1):
            gx = end_p[0] + (0.14 if mx > end_p[0] else (-0.14 if mx < end_p[0] else 0.0))
            gy = end_p[1] + (0.14 if my > end_p[1] else (-0.14 if my < end_p[1] else 0.0))
            mb.box(mats["steel"], (gx, gy, z_plat - 0.22), (0.22, 0.022, 0.22) if is_x_side else (0.022, 0.22, 0.22), bevel=0.003)
            mb.box(mats["steel"], (gx, gy, roof_z + 0.38), (0.22, 0.022, 0.22) if is_x_side else (0.022, 0.22, 0.22), bevel=0.003)

    # 5 Bearer joists & steel deck plate under JoJo tank
    for j_off in (-0.72, -0.36, 0.0, 0.36, 0.72):
        mb.box(mats["steel"], (stand_cx + j_off, stand_cy, z_plat - 0.045), (0.065, stand_hw * 2.06, 0.09), bevel=0.005)
    mb.box(mats["grate"], (stand_cx, stand_cy, z_plat + 0.012), (stand_hw * 2.08, stand_hw * 2.08, 0.024), bevel=0.004)

    # Side inspection ladder on right side of tank stand
    il_x = stand_cx + stand_hw + 0.12
    for dy in (-0.18, 0.18):
        mb.strut(mats["steel"], (il_x, stand_cy + dy, roof_z), (il_x, stand_cy + dy, z_plat + 1.45), radius=0.016)
    for ri in range(11):
        mb.cylinder(mats["galv_pipe"], (il_x, stand_cy, roof_z + 0.25 + ri * 0.28), 0.012, 0.36, segs=12, rot_euler=(math.radians(90.0), 0.0, 0.0))

    # =========================================================================
    # 5. SMOOTH 64-SEGMENT RIBBED DARK-GREEN 5000L JOJO WATER TANK
    # =========================================================================
    build_jojo_5000l_tank(mb, mats, stand_cx, stand_cy, z_plat + 0.024)

    # =========================================================================
    # 6. GALVANIZED ZINC PIPEWORK, FLANGES, 90° ELBOWS, BRASS GATE VALVE & PUMP BOX
    # =========================================================================
    pump_x, pump_y = -1.42, 2.25
    build_booster_pump_box(mb, mats, pump_x, pump_y, roof_z)

    pr = 0.032  # 64mm OD galvanized zinc pipe
    # A) Gravity outlet from lower-left JoJo tank bulkhead -> Brass Gate Valve -> 90° Elbow -> down to Booster Pump Box
    z_out = z_plat + 0.215
    p_bulkhead = Vector((stand_cx - 0.94, stand_cy, z_out))
    p_valve = Vector((stand_cx - 1.24, stand_cy, z_out))
    p_elbow1 = Vector((pump_x, stand_cy, z_out))
    p_pump_in = Vector((pump_x, stand_cy, roof_z + 0.80))

    mb.pipe_flange(mats["galv_pipe"], mats["steel"], p_bulkhead - Vector((0.04, 0, 0)), Vector((-1, 0, 0)), pipe_r=pr)
    mb.strut(mats["galv_pipe"], p_bulkhead, p_valve + Vector((0.08, 0, 0)), radius=pr, segs=20)
    build_brass_gate_valve(mb, mats, p_valve, axis_dir=Vector((-1, 0, 0)))
    e1_start, e1_end = mb.pipe_elbow_90(mb.mats if False else mats["galv_pipe"], p_elbow1, Vector((-1, 0, 0)), Vector((0, 0, -1)), bend_r=0.11, pipe_r=pr)
    mb.strut(mats["galv_pipe"], p_valve - Vector((0.08, 0, 0)), e1_start, radius=pr, segs=20)
    mb.pipe_flange(mats["galv_pipe"], mats["steel"], e1_start + Vector((0.06, 0, 0)), Vector((-1, 0, 0)), pipe_r=pr)
    mb.strut(mats["galv_pipe"], e1_end, p_pump_in, radius=pr, segs=20)
    mb.pipe_flange(mats["galv_pipe"], mats["steel"], p_pump_in + Vector((0, 0, 0.14)), Vector((0, 0, -1)), pipe_r=pr)

    # B) Supply riser pipe from roof slab -> up along right side of stand -> 90° Elbow -> into upper tank inlet
    z_inlet = z_plat + 1.82
    riser_x = stand_cx + 1.26
    riser_y = stand_cy - 0.18
    p_riser_bot = Vector((riser_x, riser_y, roof_z))
    p_riser_top = Vector((riser_x, riser_y, z_inlet))
    p_tank_in = Vector((stand_cx + 0.94, riser_y, z_inlet))
    e2_start, e2_end = mb.pipe_elbow_90(mats["galv_pipe"], p_riser_top, Vector((0, 0, 1)), Vector((-1, 0, 0)), bend_r=0.10, pipe_r=0.026)
    mb.strut(mats["galv_pipe"], p_riser_bot, e2_start, radius=0.026, segs=18)
    mb.strut(mats["galv_pipe"], e2_end, p_tank_in, radius=0.026, segs=18)
    mb.pipe_flange(mats["galv_pipe"], mats["steel"], (riser_x, riser_y, roof_z + 0.04), Vector((0, 0, 1)), pipe_r=0.026)
    mb.pipe_flange(mats["galv_pipe"], mats["steel"], (riser_x, riser_y, z_plat + 0.40), Vector((0, 0, 1)), pipe_r=0.026)
    # Pipe saddle clamps strapping riser to stand
    for cz in (roof_z + 0.85, z_plat - 0.05):
        mb.box(mats["steel"], (stand_cx + 1.15, riser_y, cz), (0.24, 0.045, 0.032), bevel=0.004)

    # C) Overflow pipe from upper-right tank bulkhead -> 90° Elbow -> down to roof drainage curb
    ov_x = stand_cx + 1.22
    ov_y = stand_cy + 0.22
    z_ov = z_plat + 1.76
    e3_start, e3_end = mb.pipe_elbow_90(mats["galv_pipe"], (ov_x, ov_y, z_ov), Vector((1, 0, 0)), Vector((0, 0, -1)), bend_r=0.09, pipe_r=0.024)
    mb.strut(mats["galv_pipe"], (stand_cx + 0.94, ov_y, z_ov), e3_start, radius=0.024, segs=18)
    mb.strut(mats["galv_pipe"], e3_end, (ov_x, ov_y, roof_z + 0.22), radius=0.024, segs=18)

    # D) Pressurized discharge pipe from booster pump box forward along roof slab toward building service riser
    p_dis_start = Vector((pump_x, pump_y - 0.28, roof_z + 0.34))
    p_dis_corner = Vector((pump_x, 0.45, roof_z + 0.34))
    p_dis_down = Vector((pump_x, 0.45, roof_z))
    e4_start, e4_end = mb.pipe_elbow_90(mats["galv_pipe"], p_dis_corner, Vector((0, -1, 0)), Vector((0, 0, -1)), bend_r=0.09, pipe_r=0.028)
    mb.strut(mats["galv_pipe"], p_dis_start, e4_start, radius=0.028, segs=18)
    mb.strut(mats["galv_pipe"], e4_end, p_dis_down, radius=0.028, segs=18)
    mb.pipe_flange(mats["galv_pipe"], mats["steel"], p_dis_down + Vector((0, 0, 0.03)), Vector((0, 0, 1)), pipe_r=0.028)

    # Finalize all objects
    uv_scales = {
        "StructuralFireEscapeSteel": 0.90,
        "PerforatedRustyGrate": 1.40,
        "RooftopChippedConcrete": 0.55,
        "GalvanizedZincPipe": 1.10,
        "PumpBoxSheetMetal": 1.00,
    }
    objs, total_v, total_f = mb.finalize_objects(bpy.context.scene.collection, uv_scales=uv_scales)
    return objs, total_v, total_f


def export_glb(out_path: str):
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    bpy.ops.file.pack_all()
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_apply=True,
    )


def render_preview(preview_path: str, samples: int = 56):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    try:
        scene.cycles.denoiser = "OPENIMAGEDENOISE"
    except Exception:
        pass
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 720
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "Filmic"
    scene.view_settings.look = "Medium High Contrast"
    scene.view_settings.exposure = -0.6

    # Nishita Physical Sky Sunlight
    world = bpy.data.worlds.new("HarareSky")
    scene.world = world
    world.use_nodes = True
    wnt = world.node_tree
    wnt.nodes.clear()
    w_out = wnt.nodes.new("ShaderNodeOutputWorld")
    bg = wnt.nodes.new("ShaderNodeBackground")
    bg.inputs["Strength"].default_value = 0.14
    sky = wnt.nodes.new("ShaderNodeTexSky")
    sky.sky_type = "NISHITA"
    sky.sun_disc = True
    sky.sun_elevation = math.radians(34.0)
    sky.sun_rotation = math.radians(-128.0)
    sky.altitude = 1480.0
    sky.air_density = 1.0
    sky.dust_density = 1.15
    wnt.links.new(sky.outputs["Color"], bg.inputs["Color"])
    wnt.links.new(bg.outputs["Background"], w_out.inputs["Surface"])

    # Ground plane + subtle rear reference backdrop wall for preview context ONLY (added after GLB export)
    bpy.ops.mesh.primitive_plane_add(size=100.0, location=(0.0, 0.0, -0.005))
    ground = bpy.context.active_object
    ground.data.materials.append(make_simple_pbr("PreviewGround", (0.14, 0.14, 0.135, 1.0), roughness=0.90))

    # Clean 3/4 architectural camera framing both full fire escape height and rooftop JoJo tank & pipes
    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = 30.0
    cam_obj = bpy.data.objects.new("PreviewCam", cam_data)
    scene.collection.objects.link(cam_obj)
    cam_pos = Vector((-16.2, -20.8, 11.2))
    target = Vector((0.0, 0.4, 8.8))
    cam_obj.location = cam_pos
    cam_obj.rotation_euler = (target - cam_pos).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam_obj

    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.03
    os.makedirs(os.path.dirname(preview_path), exist_ok=True)
    scene.render.filepath = preview_path
    try:
        bpy.ops.render.render(write_still=True)
    except RuntimeError as exc:
        if "OpenImageDenoiser" in str(exc) or "denoise" in str(exc).lower():
            scene.cycles.use_denoising = False
            scene.cycles.samples = samples
            bpy.ops.render.render(write_still=True)
        else:
            raise


def main():
    args = parse_args()
    clear_scene()
    _, total_v, total_f = build_fire_escape_and_tank()
    export_glb(args.out)
    render_preview(args.preview, samples=args.samples)
    print(f"FIRE_ESCAPE_TANK_STATS vertices={total_v} faces={total_f}")
    print(f"FIRE_ESCAPE_TANK_TEXTURES {','.join(POLYHAVEN_ASSETS)}")
    print(f"FIRE_ESCAPE_TANK_OUT {args.out}")
    print(f"FIRE_ESCAPE_TANK_PREVIEW {args.preview}")


if __name__ == "__main__":
    main()
