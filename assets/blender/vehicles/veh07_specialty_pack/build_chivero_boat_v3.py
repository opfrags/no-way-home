import os
import sys
import math
import xml.etree.ElementTree as ET
import numpy as np
import bpy
import bmesh
from mathutils import Vector, Matrix

DAE_PATH = "/tmp/veh_v3/extra_glbs/gazebo_vessel_e/meshes/Boat05.dae"
ALBEDO_PATH = "/tmp/veh_v3/chivero_boat/Boat05_Albedo_1k.jpg"
METAL_PATH = "/tmp/veh_v3/chivero_boat/Boat05_Metalness_1k.jpg"
ROUGH_PATH = "/tmp/veh_v3/chivero_boat/Boat05_Roughness_1k.jpg"
NORMAL_PATH = "/tmp/veh_v3/chivero_boat/Boat05_Normal_1k.jpg"
DECAL_PATH = "/tmp/veh_v3/chivero_boat/decal_chivero_185_1k.png"

OUT_DIR = "/working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d/output/batch3_cars_v3"
OUT_GLB = os.path.join(OUT_DIR, "veh07_chivero_boat.glb")
OUT_PNG = os.path.join(OUT_DIR, "preview_veh07_chivero_boat_v3.png")
os.makedirs(OUT_DIR, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_boat_collection():
    col = bpy.data.collections.new("ChiveroBoat")
    bpy.context.scene.collection.children.link(col)
    return col


def link_to_col(obj, col):
    for c in list(obj.users_collection):
        c.objects.unlink(obj)
    col.objects.link(obj)


def smooth_obj(obj, angle_deg=35.0):
    if obj.type != "MESH":
        return
    mesh = obj.data
    for p in mesh.polygons:
        p.use_smooth = True
    mesh.use_auto_smooth = True
    mesh.auto_smooth_angle = math.radians(angle_deg)


# ---------------------------------------------------------------------------
# 1. XML Collada Importer for Boat05.dae
# ---------------------------------------------------------------------------
def import_boat05_dae(boat_col, target_length=5.65, z_shift=-0.045):
    tree = ET.parse(DAE_PATH)
    root = tree.getroot()
    ns = {"c": "http://www.collada.org/2005/11/COLLADASchema"}
    mesh_el = root.find(".//c:library_geometries/c:geometry/c:mesh", ns)

    sources = {}
    for src in mesh_el.findall("c:source", ns):
        sid = src.attrib["id"]
        fa = src.find("c:float_array", ns)
        acc = src.find(".//c:accessor", ns)
        stride = int(acc.attrib.get("stride", 3))
        sources[sid] = np.fromstring(fa.text, sep=" ", dtype=np.float64).reshape(-1, stride)

    verts_raw = sources["Boat05-POSITION"]
    norms_raw = sources["Boat05-Normal0"]
    uvs_raw = sources["Boat05-UV0"]

    raw_len = verts_raw[:, 1].max() - verts_raw[:, 1].min()
    scale = target_length / raw_len
    pts = verts_raw * scale
    pts[:, 1] -= (pts[:, 1].max() + pts[:, 1].min()) / 2.0
    pts[:, 2] += z_shift

    tris_el = mesh_el.find("c:triangles", ns)
    p_arr = np.fromstring(tris_el.find("c:p", ns).text, sep=" ", dtype=np.int64).reshape(-1, 3, 3)

    bm = bmesh.new()
    bm_verts = [bm.verts.new((float(v[0]), float(v[1]), float(v[2]))) for v in pts]
    bm.verts.ensure_lookup_table()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    loop_normals = []
    skipped = 0
    for tri in p_arr:
        v_idx = tri[:, 0]
        n_idx = tri[:, 1]
        uv_idx = tri[:, 2]
        if len({int(v_idx[0]), int(v_idx[1]), int(v_idx[2])}) < 3:
            skipped += 1
            continue
        try:
            f = bm.faces.new((bm_verts[v_idx[0]], bm_verts[v_idx[1]], bm_verts[v_idx[2]]))
        except ValueError:
            skipped += 1
            continue
        f.smooth = True
        for k, loop in enumerate(f.loops):
            u, v = uvs_raw[uv_idx[k]]
            loop[uv_layer].uv = (float(u), float(v))
            n = norms_raw[n_idx[k]]
            nv = Vector((float(n[0]), float(n[1]), float(n[2])))
            if nv.length > 1e-6:
                nv.normalize()
            else:
                nv = Vector((0.0, 0.0, 1.0))
            loop_normals.append(nv)

    mesh = bpy.data.meshes.new("Boat05_Hull_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    mesh.use_auto_smooth = True
    if len(loop_normals) == len(mesh.loops):
        mesh.normals_split_custom_set(loop_normals)
    mesh.update()

    obj = bpy.data.objects.new("Boat05_Hull", mesh)
    link_to_col(obj, boat_col)

    # Wire all 4 PBR maps onto glossy white fiberglass gelcoat material
    mat = bpy.data.materials.new("Boat05_Gelcoat_PBR")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out_node = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out_node.inputs["Surface"])

    # Glossy fiberglass gelcoat clearcoat
    bsdf.inputs["Clearcoat"].default_value = 0.92
    bsdf.inputs["Clearcoat Roughness"].default_value = 0.035
    bsdf.inputs["IOR"].default_value = 1.52
    bsdf.inputs["Specular"].default_value = 0.65

    def load_img(path, colorspace="sRGB"):
        img = bpy.data.images.load(path, check_existing=True)
        img.colorspace_settings.name = colorspace
        img.pack()
        node = nt.nodes.new("ShaderNodeTexImage")
        node.image = img
        return node

    tex_alb = load_img(ALBEDO_PATH, "sRGB")
    tex_met = load_img(METAL_PATH, "Non-Color")
    tex_rgh = load_img(ROUGH_PATH, "Non-Color")
    tex_nrm = load_img(NORMAL_PATH, "Non-Color")

    # Map roughness to crisp glossy fiberglass range [0.05, 0.38]
    rgh_map = nt.nodes.new("ShaderNodeMapRange")
    rgh_map.inputs["From Min"].default_value = 0.0
    rgh_map.inputs["From Max"].default_value = 1.0
    rgh_map.inputs["To Min"].default_value = 0.05
    rgh_map.inputs["To Max"].default_value = 0.38

    nrm_node = nt.nodes.new("ShaderNodeNormalMap")
    nrm_node.inputs["Strength"].default_value = 0.55

    nt.links.new(tex_alb.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(tex_met.outputs["Color"], bsdf.inputs["Metallic"])
    nt.links.new(tex_rgh.outputs["Color"], rgh_map.inputs["Value"])
    nt.links.new(rgh_map.outputs["Result"], bsdf.inputs["Roughness"])
    nt.links.new(tex_nrm.outputs["Color"], nrm_node.inputs["Color"])
    nt.links.new(nrm_node.outputs["Normal"], bsdf.inputs["Normal"])

    obj.data.materials.append(mat)
    print(f"Imported Boat05: {len(mesh.vertices)} verts, {len(mesh.polygons)} tris, skipped={skipped}")
    return obj


# ---------------------------------------------------------------------------
# 2. Shared PBR Material Helpers
# ---------------------------------------------------------------------------
def make_pbr_mat(name, color, metallic=0.0, roughness=0.15, clearcoat=0.0, cc_rough=0.05, ior=1.45):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Clearcoat"].default_value = clearcoat
    bsdf.inputs["Clearcoat Roughness"].default_value = cc_rough
    bsdf.inputs["IOR"].default_value = ior
    return mat


def make_tinted_glass_mat():
    mat = bpy.data.materials.new("Windshield_Tinted_Glass")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (0.015, 0.04, 0.06, 1.0)
    bsdf.inputs["Metallic"].default_value = 0.15
    bsdf.inputs["Roughness"].default_value = 0.025
    bsdf.inputs["IOR"].default_value = 1.52
    bsdf.inputs["Specular"].default_value = 0.95
    bsdf.inputs["Clearcoat"].default_value = 1.0
    bsdf.inputs["Clearcoat Roughness"].default_value = 0.02
    bsdf.inputs["Alpha"].default_value = 0.82
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    mat.blend_method = "BLEND"
    return mat


def make_decal_mat():
    mat = bpy.data.materials.new("Hull_Registration_Decal")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = 0.07
    bsdf.inputs["Clearcoat"].default_value = 0.95
    bsdf.inputs["Clearcoat Roughness"].default_value = 0.03

    img = bpy.data.images.load(DECAL_PATH, check_existing=True)
    img.colorspace_settings.name = "sRGB"
    img.pack()
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    tex.extension = "CLIP"

    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    mat.blend_method = "BLEND"
    return mat


# ---------------------------------------------------------------------------
# 3. Raycast-Conformal Hull Stripes & Registration Decals
# ---------------------------------------------------------------------------
def raycast_hull_side(hull_obj, side_sign, y, z, offset=0.005):
    origin = Vector((side_sign * 2.5, y, z))
    direction = Vector((-side_sign, 0.0, 0.0))
    hit, loc, norm, _ = hull_obj.ray_cast(origin, direction)
    if hit:
        if norm.x * side_sign < 0:
            norm = -norm
        return loc + norm * offset, norm
    return None, None


def create_conformal_ribbon(name, hull_obj, boat_col, mat, y_vals, z_bot_fn, z_top_fn,
                            side_sign=1, nz=3, offset=0.0045, map_uv=False):
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    grid = []

    for y in y_vals:
        zb = z_bot_fn(y)
        zt = z_top_fn(y)
        col_pts = []
        ok = True
        for j in range(nz):
            t = j / (nz - 1)
            z = zb + t * (zt - zb)
            p, _ = raycast_hull_side(hull_obj, side_sign, y, z, offset=offset)
            if p is None:
                ok = False
                break
            col_pts.append(p)
        if ok:
            grid.append([bm.verts.new(p) for p in col_pts])

    n_cols = len(grid)
    for i in range(n_cols - 1):
        u0 = i / max(1, n_cols - 1)
        u1 = (i + 1) / max(1, n_cols - 1)
        uu0, uu1 = (u0, u1) if side_sign > 0 else (1.0 - u0, 1.0 - u1)
        for j in range(nz - 1):
            v0 = j / (nz - 1)
            v1 = (j + 1) / (nz - 1)
            a, b, c, d = grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]
            try:
                if side_sign > 0:
                    f = bm.faces.new((a, b, c, d))
                    uvs = [(uu0, v0), (uu1, v0), (uu1, v1), (uu0, v1)]
                else:
                    f = bm.faces.new((b, a, d, c))
                    uvs = [(uu1, v0), (uu0, v0), (uu0, v1), (uu1, v1)]
                f.smooth = True
                if map_uv:
                    for loop, uv in zip(f.loops, uvs):
                        loop[uv_layer].uv = uv
            except ValueError:
                pass

    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(mat)
    smooth_obj(obj, 45.0)
    link_to_col(obj, boat_col)
    return obj


def add_hull_stripes_and_decals(hull_obj, boat_col):
    # Rich, deep marine gelcoat pigments (linear sRGB)
    mat_navy = make_pbr_mat("Gelcoat_DeepNavy", (0.008, 0.025, 0.095), metallic=0.04, roughness=0.06, clearcoat=1.0, cc_rough=0.025)
    mat_crimson = make_pbr_mat("Gelcoat_Crimson", (0.42, 0.014, 0.024), metallic=0.03, roughness=0.07, clearcoat=1.0, cc_rough=0.025)
    mat_antifoul = make_pbr_mat("Hull_Antifouling_Navy", (0.006, 0.018, 0.055), metallic=0.0, roughness=0.22, clearcoat=0.35)
    mat_decal = make_decal_mat()

    y_stripe = np.linspace(-2.78, 2.66, 95)

    def shear_lift(y):
        t = max(0.0, (y + 0.5) / 3.3)
        return 0.14 * (t ** 1.45)

    for side_name, s in [("Stbd", 1), ("Port", -1)]:
        # Dark navy anti-fouling lower hull band right at waterline Z=0
        create_conformal_ribbon(
            f"Hull_Antifoul_{side_name}", hull_obj, boat_col, mat_antifoul,
            y_stripe,
            lambda y: -0.02 + 0.03 * max(0.0, (y - 0.8) / 2.0),
            lambda y: 0.052 + 0.055 * max(0.0, (y - 0.4) / 2.4),
            side_sign=s, nz=3, offset=0.004
        )
        # Crimson lower accent pinstripe
        create_conformal_ribbon(
            f"Hull_Stripe_Crimson_{side_name}", hull_obj, boat_col, mat_crimson,
            y_stripe,
            lambda y: 0.078 + shear_lift(y),
            lambda y: 0.106 + shear_lift(y),
            side_sign=s, nz=3, offset=0.005
        )
        # Deep Navy main hull accent band
        create_conformal_ribbon(
            f"Hull_Stripe_Navy_{side_name}", hull_obj, boat_col, mat_navy,
            y_stripe,
            lambda y: 0.120 + shear_lift(y),
            lambda y: 0.205 + shear_lift(y),
            side_sign=s, nz=4, offset=0.0055
        )
        # Flush Registration Decal: "CHIVERO 185  ZW-CHV-07"
        y_decal = np.linspace(-0.95, 1.05, 44)
        create_conformal_ribbon(
            f"Hull_Decal_CHIVERO_{side_name}", hull_obj, boat_col, mat_decal,
            y_decal,
            lambda y: 0.215 + shear_lift(y) * 0.70,
            lambda y: 0.395 + shear_lift(y) * 0.70,
            side_sign=s, nz=6, offset=0.0065, map_uv=True
        )


# ---------------------------------------------------------------------------
# 4. Detailed Rear Outboard Motor (Yamaha/Suzuki 150HP Style)
# ---------------------------------------------------------------------------
def add_outboard_motor(boat_col, transom_y=-2.825):
    mat_cowl = make_pbr_mat("Outboard_Cowl_Black", (0.012, 0.014, 0.018), metallic=0.25, roughness=0.08, clearcoat=1.0, cc_rough=0.025)
    mat_leg = make_pbr_mat("Outboard_Leg_DarkGrey", (0.035, 0.040, 0.048), metallic=0.50, roughness=0.22, clearcoat=0.5)
    mat_chrome = make_pbr_mat("Stainless_Marine", (0.86, 0.88, 0.90), metallic=1.0, roughness=0.07)
    mat_crimson = make_pbr_mat("Outboard_Trim_Crimson", (0.48, 0.018, 0.028), metallic=0.15, roughness=0.10, clearcoat=0.95)
    mat_prop = make_pbr_mat("Outboard_Prop_Black", (0.02, 0.022, 0.026), metallic=0.70, roughness=0.18, clearcoat=0.4)

    motor_root = bpy.data.objects.new("Outboard_Motor_Root", None)
    motor_root.location = (0.0, transom_y, -0.07)
    link_to_col(motor_root, boat_col)

    def add_part(name, mesh, loc, rot=(0, 0, 0), scale=(1, 1, 1), mat=None, smooth=True):
        o = bpy.data.objects.new(name, mesh)
        o.location = loc
        o.rotation_euler = rot
        o.scale = scale
        if mat:
            o.data.materials.append(mat)
        if smooth:
            smooth_obj(o, 40.0)
        link_to_col(o, boat_col)
        o.parent = motor_root
        return o

    # A. Transom Clamp Bracket & Dual Hydraulic Tilt/Trim Cylinders
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=0.03, segments=3, affect="EDGES")
    m = bpy.data.meshes.new("OB_Bracket")
    bm.to_mesh(m); bm.free()
    add_part("OB_Transom_Bracket", m, (0.0, -0.05, 0.36), scale=(0.30, 0.16, 0.32), mat=mat_leg)

    for sx in (-0.095, 0.095):
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, segments=20, radius1=0.024, radius2=0.024, depth=0.28)
        m = bpy.data.meshes.new(f"OB_Ram_{sx}")
        bm.to_mesh(m); bm.free()
        add_part(f"OB_Trim_Ram_{sx:+.2f}", m, (sx, -0.14, 0.25), rot=(math.radians(18), 0, 0), mat=mat_chrome)

    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=18, radius1=0.016, radius2=0.016, depth=0.44)
    m = bpy.data.meshes.new("OB_SteerBar")
    bm.to_mesh(m); bm.free()
    add_part("OB_Steering_Bar", m, (0.0, 0.04, 0.46), rot=(0, math.radians(90), 0), mat=mat_chrome)

    # B. Sculpted Aerodynamic Cowling
    cowl_sections = [
        (0.45, -0.12, -0.58, 0.155),
        (0.52, -0.10, -0.63, 0.185),
        (0.68, -0.08, -0.66, 0.205),
        (0.86, -0.10, -0.64, 0.195),
        (1.00, -0.16, -0.56, 0.160),
        (1.08, -0.22, -0.47, 0.105),
        (1.12, -0.26, -0.42, 0.045),
    ]
    bm = bmesh.new()
    n_ring = 32
    rings = []
    for z, yf, yb, hw in cowl_sections:
        yc = 0.5 * (yf + yb)
        ry = 0.5 * (yf - yb)
        ring = []
        for k in range(n_ring):
            ang = 2.0 * math.pi * k / n_ring
            ca, sa = math.cos(ang), math.sin(ang)
            x = hw * math.copysign(abs(ca) ** 0.78, ca)
            y = yc + ry * math.copysign(abs(sa) ** 0.85, sa)
            ring.append(bm.verts.new((x, y, z)))
        rings.append(ring)

    for r in range(len(rings) - 1):
        for k in range(n_ring):
            kn = (k + 1) % n_ring
            f = bm.faces.new((rings[r][k], rings[r][kn], rings[r + 1][kn], rings[r + 1][k]))
            f.smooth = True
    bm.faces.new(list(reversed(rings[0]))).smooth = True
    bm.faces.new(rings[-1]).smooth = True
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    m_cowl = bpy.data.meshes.new("OB_Cowling_Mesh")
    bm.to_mesh(m_cowl); bm.free()
    add_part("OB_Cowling", m_cowl, (0.0, 0.0, 0.0), mat=mat_cowl)

    # Flush side crimson & silver cowl accent stripes (tucked neatly into cowling flanks)
    for sx in (-1, 1):
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=0.14, segments=2, affect="EDGES")
        m_acc = bpy.data.meshes.new(f"OB_CowlStripe_{sx}")
        bm.to_mesh(m_acc); bm.free()
        add_part(f"OB_Cowl_CrimsonStripe_{sx}", m_acc, (sx * 0.188, -0.37, 0.83),
                 rot=(math.radians(-5), 0, 0), scale=(0.018, 0.28, 0.028), mat=mat_crimson)
        bm2 = bmesh.new()
        bmesh.ops.create_cube(bm2, size=1.0)
        bmesh.ops.bevel(bm2, geom=list(bm2.edges), offset=0.14, segments=2, affect="EDGES")
        m_acc2 = bpy.data.meshes.new(f"OB_CowlChrome_{sx}")
        bm2.to_mesh(m_acc2); bm2.free()
        add_part(f"OB_Cowl_SilverTrim_{sx}", m_acc2, (sx * 0.190, -0.37, 0.87),
                 rot=(math.radians(-5), 0, 0), scale=(0.016, 0.24, 0.018), mat=mat_chrome)

    # C. Streamlined Midsection Exhaust Leg
    leg_sections = [
        (0.47, -0.15, -0.52, 0.125),
        (0.30, -0.17, -0.46, 0.095),
        (0.10, -0.18, -0.43, 0.072),
        (-0.08, -0.19, -0.42, 0.058),
        (-0.20, -0.20, -0.40, 0.050),
    ]
    bm = bmesh.new()
    l_rings = []
    for z, yf, yb, hw in leg_sections:
        yc = 0.5 * (yf + yb)
        ry = 0.5 * (yf - yb)
        ring = []
        for k in range(24):
            ang = 2.0 * math.pi * k / 24
            ring.append(bm.verts.new((hw * math.cos(ang), yc + ry * math.sin(ang), z)))
        l_rings.append(ring)
    for r in range(len(l_rings) - 1):
        for k in range(24):
            kn = (k + 1) % 24
            f = bm.faces.new((l_rings[r][k], l_rings[r][kn], l_rings[r + 1][kn], l_rings[r + 1][k]))
            f.smooth = True
    bm.faces.new(list(reversed(l_rings[0])))
    bm.faces.new(l_rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    m_leg = bpy.data.meshes.new("OB_Leg_Mesh")
    bm.to_mesh(m_leg); bm.free()
    add_part("OB_Midsection_Leg", m_leg, (0.0, 0.0, 0.0), mat=mat_leg)

    # D. Anti-Ventilation / Cavitation Plate
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=0.10, segments=2, affect="EDGES")
    m_cav = bpy.data.meshes.new("OB_CavPlate")
    bm.to_mesh(m_cav); bm.free()
    add_part("OB_Cavitation_Plate", m_cav, (0.0, -0.34, -0.07), scale=(0.24, 0.34, 0.018), mat=mat_leg)

    # E. Gearcase Torpedo Bullet
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=14, radius=1.0)
    m_torp = bpy.data.meshes.new("OB_Torpedo")
    bm.to_mesh(m_torp); bm.free()
    add_part("OB_Gearcase_Torpedo", m_torp, (0.0, -0.30, -0.20), scale=(0.062, 0.21, 0.062), mat=mat_leg)

    # F. Vertical Skeg / Trim Fin under gearcase
    bm = bmesh.new()
    v1 = bm.verts.new((0.0, -0.18, -0.22))
    v2 = bm.verts.new((0.0, -0.44, -0.22))
    v3 = bm.verts.new((0.0, -0.42, -0.39))
    v4 = bm.verts.new((0.0, -0.28, -0.39))
    f = bm.faces.new((v1, v2, v3, v4))
    bmesh.ops.solidify(bm, geom=[f], thickness=0.014)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    m_skeg = bpy.data.meshes.new("OB_Skeg")
    bm.to_mesh(m_skeg); bm.free()
    add_part("OB_Skeg_TrimFin", m_skeg, (0.007, 0.0, 0.0), mat=mat_leg)

    # G. 3-Blade Twisted Marine Propeller
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=24, radius1=0.044, radius2=0.036, depth=0.11)
    m_hub = bpy.data.meshes.new("OB_PropHub")
    bm.to_mesh(m_hub); bm.free()
    add_part("OB_Propeller_Hub", m_hub, (0.0, -0.47, -0.20), rot=(math.radians(90), 0, 0), mat=mat_prop)

    for b_idx in range(3):
        ang_z = math.radians(b_idx * 120.0)
        bm = bmesh.new()
        blade_pts = [
            (0.035, 0.022, 0.009, 28.0),
            (0.075, 0.046, 0.007, 36.0),
            (0.120, 0.056, 0.005, 42.0),
            (0.155, 0.044, 0.004, 46.0),
            (0.175, 0.018, 0.003, 48.0),
        ]
        b_rings = []
        for r_dist, chord, thick, pitch_deg in blade_pts:
            p_rad = math.radians(pitch_deg)
            ring = []
            for k in range(12):
                a = 2.0 * math.pi * k / 12
                lx = chord * math.cos(a)
                ly = thick * math.sin(a)
                rx = lx * math.cos(p_rad) - ly * math.sin(p_rad)
                ry = lx * math.sin(p_rad) + ly * math.cos(p_rad)
                ring.append(bm.verts.new((rx, ry, r_dist)))
            b_rings.append(ring)
        for r in range(len(b_rings) - 1):
            for k in range(12):
                kn = (k + 1) % 12
                f = bm.faces.new((b_rings[r][k], b_rings[r][kn], b_rings[r + 1][kn], b_rings[r + 1][k]))
                f.smooth = True
        bm.faces.new(list(reversed(b_rings[0])))
        bm.faces.new(b_rings[-1])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        m_blade = bpy.data.meshes.new(f"OB_PropBlade_{b_idx}")
        bm.to_mesh(m_blade); bm.free()
        add_part(f"OB_Propeller_Blade_{b_idx+1}", m_blade, (0.0, -0.47, -0.20),
                 rot=(0.0, ang_z, 0.0), mat=mat_prop)


# ---------------------------------------------------------------------------
# 5. Stainless Steel Bow Rail & Mooring Cleats
# ---------------------------------------------------------------------------
def raycast_deck_down(hull_obj, x, y, z_start=1.15):
    hit, loc, norm, _ = hull_obj.ray_cast(Vector((x, y, z_start)), Vector((0.0, 0.0, -1.0)))
    if hit:
        return loc, norm
    return None, None


def create_tube_along_points(name, pts, radius, mat, boat_col):
    curve_data = bpy.data.curves.new(name + "_Curve", type="CURVE")
    curve_data.dimensions = "3D"
    curve_data.bevel_depth = radius
    curve_data.bevel_resolution = 4
    curve_data.use_fill_caps = True

    spline = curve_data.splines.new("POLY")
    spline.points.add(len(pts) - 1)
    for i, p in enumerate(pts):
        spline.points[i].co = (p.x, p.y, p.z, 1.0)

    obj = bpy.data.objects.new(name, curve_data)
    obj.data.materials.append(mat)
    link_to_col(obj, boat_col)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.convert(target="MESH")
    obj = bpy.context.active_object
    smooth_obj(obj, 45.0)
    obj.select_set(False)
    return obj


def add_bow_rail_and_cleats(hull_obj, boat_col):
    mat_ss = make_pbr_mat("Stainless_Steel_316", (0.86, 0.88, 0.90), metallic=1.0, roughness=0.07)

    # Sample bow gunwale contour strictly forward of cabin (Y=1.58..2.76) so rail never jumps onto cabin roof
    y_rail = [1.58, 1.82, 2.08, 2.34, 2.58, 2.75]
    side_base_pts = {1: [], -1: []}
    for s in (1, -1):
        for y in y_rail:
            hit_p = None
            for z_try in (0.76, 0.70, 0.64, 0.58):
                p, _ = raycast_hull_side(hull_obj, s, y, z_try, offset=0.0)
                if p is not None:
                    hit_p = p
                    break
            if hit_p is None:
                continue
            x_deck = hit_p.x - s * 0.065 if abs(hit_p.x) > 0.12 else s * 0.04
            d_loc, _ = raycast_deck_down(hull_obj, x_deck, y, z_start=1.10)
            if d_loc is not None:
                side_base_pts[s].append(d_loc)

    rail_height = 0.24
    port_top = [Vector((p.x, p.y, p.z + rail_height + 0.05 * max(0, (p.y - 2.0) / 0.8))) for p in side_base_pts[-1]]
    stbd_top = [Vector((p.x, p.y, p.z + rail_height + 0.05 * max(0, (p.y - 2.0) / 0.8))) for p in side_base_pts[1]]

    if port_top and stbd_top:
        bow_apex = Vector((0.0, 2.82, max(port_top[-1].z, stbd_top[-1].z) + 0.03))
        full_rail_pts = port_top + [bow_apex] + list(reversed(stbd_top))
        create_tube_along_points("Bow_Rail_TopTube", full_rail_pts, 0.015, mat_ss, boat_col)

        for s_idx, (base_list, top_list) in enumerate([(side_base_pts[-1], port_top), (side_base_pts[1], stbd_top)]):
            for idx in (0, 2, 4, len(base_list) - 1):
                if idx < len(base_list):
                    bp = base_list[idx]
                    tp = top_list[idx]
                    create_tube_along_points(f"Bow_Rail_Post_{s_idx}_{idx}", [bp, tp], 0.012, mat_ss, boat_col)
                    bm = bmesh.new()
                    bmesh.ops.create_cone(bm, cap_ends=True, segments=16, radius1=0.028, radius2=0.022, depth=0.014)
                    m_fl = bpy.data.meshes.new(f"Bow_Flange_{s_idx}_{idx}")
                    bm.to_mesh(m_fl); bm.free()
                    fl = bpy.data.objects.new(f"Bow_Rail_Flange_{s_idx}_{idx}", m_fl)
                    fl.location = (bp.x, bp.y, bp.z + 0.005)
                    fl.data.materials.append(mat_ss)
                    smooth_obj(fl, 40.0)
                    link_to_col(fl, boat_col)

    # 5 Stainless Steel Marine Horn Cleats (1 Bow + 2 Midship + 2 Stern)
    cleat_spots = [
        ("Cleat_Bow", 0.0, 2.52, 0.0),
        ("Cleat_Mid_Stbd", 0.94, -0.45, 0.0),
        ("Cleat_Mid_Port", -0.94, -0.45, 0.0),
        ("Cleat_Stern_Stbd", 0.88, -2.52, 0.0),
        ("Cleat_Stern_Port", -0.88, -2.52, 0.0),
    ]
    for cname, cx, cy, rot_z in cleat_spots:
        d_loc, _ = raycast_deck_down(hull_obj, cx, cy, z_start=1.15)
        if d_loc is None:
            continue
        bm = bmesh.new()
        m_base = bmesh.ops.create_cone(bm, cap_ends=True, segments=18, radius1=0.030, radius2=0.026, depth=0.012)
        bmesh.ops.scale(bm, vec=(0.75, 1.8, 1.0), verts=m_base["verts"])
        for sy in (-0.026, 0.026):
            r_post = bmesh.ops.create_cone(bm, cap_ends=True, segments=12, radius1=0.011, radius2=0.009, depth=0.032)
            bmesh.ops.translate(bm, vec=(0.0, sy, 0.020), verts=r_post["verts"])
        r_horn = bmesh.ops.create_cone(bm, cap_ends=True, segments=14, radius1=0.012, radius2=0.012, depth=0.145)
        bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(90), 3, "X"), verts=r_horn["verts"])
        bmesh.ops.translate(bm, vec=(0.0, 0.0, 0.038), verts=r_horn["verts"])

        mesh_c = bpy.data.meshes.new(cname + "_Mesh")
        bm.to_mesh(mesh_c); bm.free()
        c_obj = bpy.data.objects.new(cname, mesh_c)
        c_obj.location = (d_loc.x, d_loc.y, d_loc.z + 0.004)
        c_obj.rotation_euler = (0.0, 0.0, rot_z)
        c_obj.data.materials.append(mat_ss)
        smooth_obj(c_obj, 40.0)
        link_to_col(c_obj, boat_col)


# ---------------------------------------------------------------------------
# 6. Glossy Tinted Wraparound Windshield Overlay & Aft/Cockpit Helm Steering Wheel
# ---------------------------------------------------------------------------
def add_windshield_and_helm(hull_obj, boat_col):
    mat_glass = make_tinted_glass_mat()
    mat_frame = make_pbr_mat("Windshield_Frame_Alum", (0.08, 0.09, 0.11), metallic=0.88, roughness=0.20)
    mat_ss = make_pbr_mat("Helm_Stainless", (0.86, 0.88, 0.90), metallic=1.0, roughness=0.07)
    mat_grip = make_pbr_mat("Helm_BlackGrip", (0.02, 0.022, 0.025), metallic=0.05, roughness=0.42)

    # Fit a crisp dark-tinted glass wraparound visor flush over Boat05's front cabin windshield
    # Raycast onto front cabin face (Y=1.2..1.6, Z=0.95..1.35) to sit seamlessly 6mm proud of cabin glass
    ws_bot, ws_top = [], []
    xs = np.linspace(-0.72, 0.72, 19)
    for x in xs:
        hit_b, loc_b, n_b, _ = hull_obj.ray_cast(Vector((x, 2.5, 0.98)), Vector((0.0, -1.0, 0.0)))
        hit_t, loc_t, n_t, _ = hull_obj.ray_cast(Vector((x, 2.5, 1.33)), Vector((0.0, -1.0, 0.0)))
        if hit_b and hit_t and loc_b.y > 0.7 and loc_t.y > 0.5:
            ws_bot.append(loc_b + Vector((0.0, 0.012, 0.0)))
            ws_top.append(loc_t + Vector((0.0, 0.012, 0.0)))

    if len(ws_bot) >= 4:
        bm = bmesh.new()
        vb = [bm.verts.new(p) for p in ws_bot]
        vt = [bm.verts.new(p) for p in ws_top]
        for i in range(len(ws_bot) - 1):
            f = bm.faces.new((vb[i], vb[i + 1], vt[i + 1], vt[i]))
            f.smooth = True
        bmesh.ops.solidify(bm, geom=list(bm.faces), thickness=0.008)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        m_ws = bpy.data.meshes.new("Tinted_Windshield_Glass_Mesh")
        bm.to_mesh(m_ws); bm.free()
        ws_obj = bpy.data.objects.new("Tinted_Windshield_Glass", m_ws)
        ws_obj.data.materials.append(mat_glass)
        smooth_obj(ws_obj, 45.0)
        link_to_col(ws_obj, boat_col)

        create_tube_along_points("Windshield_TopTrim", ws_top, 0.012, mat_frame, boat_col)
        create_tube_along_points("Windshield_BotTrim", ws_bot, 0.012, mat_frame, boat_col)

    # Cockpit / Second-Station Helm Steering Wheel + Binnacle Pod on starboard aft cabin bulkhead
    # Clearly visible in the open cockpit from the hero front-3/4 view!
    helm_loc = Vector((0.52, -0.22, 0.78))
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=0.08, segments=3, affect="EDGES")
    m_pod = bpy.data.meshes.new("Helm_Pod_Mesh")
    bm.to_mesh(m_pod); bm.free()
    pod = bpy.data.objects.new("Helm_Dash_Pod", m_pod)
    pod.location = (helm_loc.x, helm_loc.y + 0.14, helm_loc.z - 0.02)
    pod.scale = (0.32, 0.24, 0.22)
    pod.data.materials.append(mat_frame)
    smooth_obj(pod, 40.0)
    link_to_col(pod, boat_col)

    wheel_root = bpy.data.objects.new("Helm_Steering_Wheel_Root", None)
    wheel_root.location = (helm_loc.x, helm_loc.y - 0.02, helm_loc.z + 0.04)
    wheel_root.rotation_euler = (math.radians(68), 0.0, 0.0)
    link_to_col(wheel_root, boat_col)

    bpy.ops.mesh.primitive_torus_add(
        major_radius=0.175, minor_radius=0.017,
        major_segments=36, minor_segments=14,
        location=(0, 0, 0)
    )
    rim = bpy.context.active_object
    rim.name = "Helm_Wheel_Rim"
    rim.data.materials.append(mat_grip)
    smooth_obj(rim, 45.0)
    link_to_col(rim, boat_col)
    rim.parent = wheel_root

    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=20, radius1=0.036, radius2=0.028, depth=0.065)
    m_whub = bpy.data.meshes.new("Helm_Hub_Mesh")
    bm.to_mesh(m_whub); bm.free()
    whub = bpy.data.objects.new("Helm_Wheel_Hub", m_whub)
    whub.location = (0, 0, -0.02)
    whub.data.materials.append(mat_ss)
    smooth_obj(whub, 40.0)
    link_to_col(whub, boat_col)
    whub.parent = wheel_root

    for k in range(5):
        ang = math.radians(k * 72.0)
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, segments=12, radius1=0.008, radius2=0.006, depth=0.165)
        m_sp = bpy.data.meshes.new(f"Helm_Spoke_{k}")
        bm.to_mesh(m_sp); bm.free()
        sp = bpy.data.objects.new(f"Helm_Wheel_Spoke_{k+1}", m_sp)
        sp.location = (0.088 * math.cos(ang), 0.088 * math.sin(ang), -0.008)
        sp.rotation_euler = (0.0, math.radians(90), ang)
        sp.data.materials.append(mat_ss)
        smooth_obj(sp, 40.0)
        link_to_col(sp, boat_col)
        sp.parent = wheel_root

    # Side-mount chrome throttle binnacle lever
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=14, radius1=0.009, radius2=0.007, depth=0.16)
    m_thr = bpy.data.meshes.new("Helm_Throttle")
    bm.to_mesh(m_thr); bm.free()
    thr = bpy.data.objects.new("Helm_Throttle_Lever", m_thr)
    thr.location = (helm_loc.x + 0.22, helm_loc.y + 0.05, helm_loc.z + 0.06)
    thr.rotation_euler = (math.radians(-22), 0.0, 0.0)
    thr.data.materials.append(mat_ss)
    smooth_obj(thr, 40.0)
    link_to_col(thr, boat_col)


# ---------------------------------------------------------------------------
# 7. Export GLB (Boat Only — NO Water Plane!)
# ---------------------------------------------------------------------------
def export_boat_glb(boat_col):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in boat_col.objects:
        obj.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=OUT_GLB,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
    )
    size_mb = os.path.getsize(OUT_GLB) / (1024 * 1024)
    print(f"Exported GLB (boat only): {OUT_GLB} ({size_mb:.2f} MB)")


# ---------------------------------------------------------------------------
# 8. Lake Chivero Water Plane + Nishita Sky + Cycles Hero Render
# ---------------------------------------------------------------------------
def add_lake_chivero_water():
    bpy.ops.mesh.primitive_plane_add(size=240.0, location=(0.0, 0.0, 0.0))
    water = bpy.context.active_object
    water.name = "Lake_Chivero_Water"

    mat = bpy.data.materials.new("Lake_Chivero_Water_Mat")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    # Rich dark greenish-blue Lake Chivero water with mirror-like sky & hull reflection
    bsdf.inputs["Base Color"].default_value = (0.008, 0.038, 0.042, 1.0)
    bsdf.inputs["Metallic"].default_value = 0.0
    bsdf.inputs["Roughness"].default_value = 0.042
    bsdf.inputs["IOR"].default_value = 1.333
    bsdf.inputs["Specular"].default_value = 0.72
    bsdf.inputs["Clearcoat"].default_value = 0.60
    bsdf.inputs["Clearcoat Roughness"].default_value = 0.02

    tex_coord = nt.nodes.new("ShaderNodeTexCoord")
    mapping = nt.nodes.new("ShaderNodeMapping")
    mapping.inputs["Scale"].default_value = (42.0, 42.0, 1.0)
    nt.links.new(tex_coord.outputs["UV"], mapping.inputs["Vector"])

    w_img = bpy.data.images.load("/tmp/veh_v3/chivero_boat/lake_water_normal.png", check_existing=True)
    w_img.colorspace_settings.name = "Non-Color"
    w_tex = nt.nodes.new("ShaderNodeTexImage")
    w_tex.image = w_img
    nt.links.new(mapping.outputs["Vector"], w_tex.inputs["Vector"])

    nrm = nt.nodes.new("ShaderNodeNormalMap")
    nrm.inputs["Strength"].default_value = 0.48
    nt.links.new(w_tex.outputs["Color"], nrm.inputs["Color"])
    nt.links.new(nrm.outputs["Normal"], bsdf.inputs["Normal"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    water.data.materials.append(mat)
    return water


def setup_world_and_cycles():
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    try:
        scene.cycles.use_denoising = True
        scene.cycles.denoiser = "OPENIMAGEDENOISE"
    except Exception:
        scene.cycles.use_denoising = False

    is_diag = "--diag" in sys.argv
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.10
    scene.cycles.adaptive_min_samples = 12
    scene.cycles.max_bounces = 3
    scene.cycles.diffuse_bounces = 1
    scene.cycles.glossy_bounces = 2
    scene.cycles.transmission_bounces = 3
    scene.cycles.transparent_max_bounces = 4
    scene.cycles.caustics_reflective = False
    scene.cycles.caustics_refractive = False

    if is_diag:
        scene.cycles.samples = 12
        scene.render.resolution_x = 800
        scene.render.resolution_y = 450
    else:
        scene.cycles.samples = 64
        scene.render.resolution_x = 1600
        scene.render.resolution_y = 900

    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"

    # Filmic Medium High Contrast with calibrated Nishita exposure (no blow-out!)
    scene.view_settings.view_transform = "Filmic"
    scene.view_settings.look = "Medium High Contrast"
    scene.view_settings.exposure = -1.85

    world = bpy.data.worlds.new("Lake_Chivero_Sky")
    scene.world = world
    world.use_nodes = True
    nt = world.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputWorld")
    bg = nt.nodes.new("ShaderNodeBackground")
    sky = nt.nodes.new("ShaderNodeTexSky")
    sky.sky_type = "NISHITA"
    sky.sun_disc = True
    sky.sun_size = math.radians(0.65)
    sky.sun_intensity = 0.95
    sky.sun_elevation = math.radians(28.0)
    sky.sun_rotation = math.radians(68.0)  # Warm golden-hour side-front key light
    sky.altitude = 1369.0  # Lake Chivero / Harare elevation (m)
    sky.air_density = 1.0
    sky.dust_density = 0.6
    sky.ozone_density = 2.4  # Rich deep blue African sky

    # Calibrated physical Nishita strength so sky is rich blue and white gelcoat has crisp tonal modeling
    bg.inputs["Strength"].default_value = 0.14
    nt.links.new(sky.outputs["Color"], bg.inputs["Color"])
    nt.links.new(bg.outputs["Background"], out.inputs["Surface"])


def setup_hero_camera():
    scene = bpy.context.scene
    cam_data = bpy.data.cameras.new("Hero_Cam")
    cam_data.lens = 48.0
    cam_data.clip_start = 0.1
    cam_data.clip_end = 500.0
    cam_obj = bpy.data.objects.new("Hero_Cam", cam_data)
    scene.collection.objects.link(cam_obj)
    scene.camera = cam_obj

    # Clean hero front-3/4 framing showing full boat from bow pulpit to stern outboard + water reflections
    cam_pos = Vector((7.35, 5.15, 2.05))
    target = Vector((0.0, 0.05, 0.62))
    cam_obj.location = (cam_pos[0]*1.28, cam_pos[1]*1.28, cam_pos[2]*1.18)
    direction = target - cam_pos
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    return cam_obj


def main():
    clear_scene()
    boat_col = make_boat_collection()
    hull_obj = import_boat05_dae(boat_col, target_length=5.65, z_shift=-0.045)

    bpy.context.view_layer.update()

    add_hull_stripes_and_decals(hull_obj, boat_col)
    add_outboard_motor(boat_col, transom_y=-2.825)
    add_bow_rail_and_cleats(hull_obj, boat_col)
    add_windshield_and_helm(hull_obj, boat_col)

    is_diag = "--diag" in sys.argv
    if not is_diag:
        export_boat_glb(boat_col)

    add_lake_chivero_water()
    setup_world_and_cycles()
    setup_hero_camera()

    out_img = "/tmp/veh_v3/chivero_boat/diag_qa.png" if is_diag else OUT_PNG
    bpy.context.scene.render.filepath = out_img
    bpy.ops.render.render(write_still=True)
    print(f"Rendered preview: {out_img}")


if __name__ == "__main__":
    main()
