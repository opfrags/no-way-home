import os
import math
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler
from mathutils.bvhtree import BVHTree

BASE_GLB = "/tmp/veh_v3/openx/extracted/vehicles/mercedes_sprinter_2006/mercedes_sprinter_2006.glb"
TEX_DIR = "/tmp/veh_v3/armored_van/textures"
OUT_GLB = "/working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d/output/batch3_cars_v3/veh07_armored_van.glb"
OUT_RENDER = "/working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d/output/batch3_cars_v3/preview_veh07_armored_van_v3.png"

os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)


def set_bsdf(bsdf, name, val):
    if name in bsdf.inputs:
        bsdf.inputs[name].default_value = val


def make_pbr_mat(name, base_color, metallic=0.0, roughness=0.5, clearcoat=0.0,
                 bump_scale=0.0, bump_strength=0.0, emission=None, emission_strength=0.0,
                 transmission=0.0, ior=1.45, alpha=1.0):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    set_bsdf(bsdf, "Base Color", (*base_color, 1.0) if len(base_color) == 3 else base_color)
    set_bsdf(bsdf, "Metallic", metallic)
    set_bsdf(bsdf, "Roughness", roughness)
    set_bsdf(bsdf, "Clearcoat", clearcoat)
    set_bsdf(bsdf, "Clearcoat Roughness", 0.18)
    set_bsdf(bsdf, "Transmission", transmission)
    set_bsdf(bsdf, "IOR", ior)
    set_bsdf(bsdf, "Alpha", alpha)
    if emission is not None and emission_strength > 0:
        set_bsdf(bsdf, "Emission", (*emission, 1.0) if len(emission) == 3 else emission)
        set_bsdf(bsdf, "Emission Strength", emission_strength)

    if bump_scale > 0 and bump_strength > 0:
        tex_coord = nt.nodes.new("ShaderNodeTexCoord")
        noise = nt.nodes.new("ShaderNodeTexNoise")
        noise.inputs["Scale"].default_value = bump_scale
        noise.inputs["Detail"].default_value = 6.0
        noise.inputs["Roughness"].default_value = 0.65
        bump = nt.nodes.new("ShaderNodeBump")
        bump.inputs["Strength"].default_value = bump_strength
        bump.inputs["Distance"].default_value = 0.004
        nt.links.new(tex_coord.outputs["Object"], noise.inputs["Vector"])
        nt.links.new(noise.outputs["Fac"], bump.inputs["Height"])
        nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])

    return mat


def make_image_mat(name, img_path, metallic=0.12, roughness=0.34, use_alpha=False, emission_strength=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    if use_alpha:
        mat.blend_method = "BLEND"
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    tex = nt.nodes.new("ShaderNodeTexImage")
    img = bpy.data.images.load(img_path, check_existing=True)
    img.pack()
    tex.image = img
    tex.extension = "CLIP"

    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    if use_alpha:
        nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
    set_bsdf(bsdf, "Metallic", metallic)
    set_bsdf(bsdf, "Roughness", roughness)
    set_bsdf(bsdf, "Clearcoat", 0.15)
    if emission_strength > 0:
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission"])
        set_bsdf(bsdf, "Emission Strength", emission_strength)
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def link_to_col(obj, col):
    for c in list(obj.users_collection):
        c.objects.unlink(obj)
    col.objects.link(obj)


def add_box(name, center, size, mat, col, rot_euler=(0, 0, 0), bevel_width=0.0):
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    if bevel_width > 0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel_width, segments=2, affect="EDGES", clamp_overlap=True)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = center
    obj.rotation_euler = rot_euler
    obj.data.materials.append(mat)
    link_to_col(obj, col)
    return obj


def add_cylinder(name, p1, p2, radius, mat, col, segments=16, r2=None):
    v1 = Vector(p1)
    v2 = Vector(p2)
    diff = v2 - v1
    length = diff.length
    if length < 1e-6:
        return None
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segments,
        radius1=radius,
        radius2=r2 if r2 is not None else radius,
        depth=length,
    )
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = (v1 + v2) * 0.5
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(diff.normalized())
    obj.data.materials.append(mat)
    for p in obj.data.polygons:
        p.use_smooth = True
    link_to_col(obj, col)
    return obj


def build_combined_bvh(objs):
    deps = bpy.context.evaluated_depsgraph_get()
    bm = bmesh.new()
    for o in objs:
        if o.type != "MESH":
            continue
        eo = o.evaluated_get(deps)
        me = eo.to_mesh()
        me.transform(o.matrix_world)
        bm.from_mesh(me)
        eo.to_mesh_clear()
    bvh = BVHTree.FromBMesh(bm)
    bm.free()
    return bvh


def ray_side_y(bvh, x, z, side, fallback=0.95):
    # side = +1 (+Y left) or -1 (-Y right)
    origin = Vector((x, side * 2.0, z))
    direction = Vector((0.0, -side, 0.0))
    loc, norm, idx, dist = bvh.ray_cast(origin, direction, 2.5)
    if loc is not None:
        return loc.y
    return side * fallback


def ray_roof_z(bvh, x, y, fallback=2.57):
    origin = Vector((x, y, 3.5))
    direction = Vector((0.0, 0.0, -1.0))
    loc, norm, idx, dist = bvh.ray_cast(origin, direction, 2.0)
    if loc is not None:
        return loc.z
    return fallback


def ray_front_x(bvh, y, z, fallback=3.00):
    origin = Vector((4.0, y, z))
    direction = Vector((-1.0, 0.0, 0.0))
    loc, norm, idx, dist = bvh.ray_cast(origin, direction, 2.0)
    if loc is not None:
        return loc.x
    return fallback


def ray_rear_x(bvh, y, z, fallback=-2.80):
    origin = Vector((-4.0, y, z))
    direction = Vector((1.0, 0.0, 0.0))
    loc, norm, idx, dist = bvh.ray_cast(origin, direction, 2.0)
    if loc is not None:
        return loc.x
    return fallback


def add_contoured_side_plate(name, bvh, x0, x1, z0, z1, side, offset_out, thickness, mat, col, nx=6, nz=5, add_bolts=True, bolt_mat=None):
    """Creates a thick beveled armor plate hugging the van's side surface cleanly."""
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()

    xs = [x0 + (x1 - x0) * i / (nx - 1) for i in range(nx)]
    zs = [z0 + (z1 - z0) * j / (nz - 1) for j in range(nz)]

    # Sample smooth Y profile per Z row (averaged across X so plate is flat-rolled armor steel, not noisy)
    y_rows = []
    for z in zs:
        ys = [abs(ray_side_y(bvh, x, z, side, 0.94)) for x in xs]
        # Take max so plate never sinks into bulges
        y_rows.append(max(ys))

    outer_grid = []
    inner_grid = []
    for j, z in enumerate(zs):
        y_out = side * (y_rows[j] + offset_out + thickness)
        y_in = side * (y_rows[j] + offset_out - 0.008)  # slight embed so zero gap
        row_out = []
        row_in = []
        for x in xs:
            row_out.append(bm.verts.new((x, y_out, z)))
            row_in.append(bm.verts.new((x, y_in, z)))
        outer_grid.append(row_out)
        inner_grid.append(row_in)

    # Outer faces
    for j in range(nz - 1):
        for i in range(nx - 1):
            v00 = outer_grid[j][i]
            v10 = outer_grid[j][i + 1]
            v11 = outer_grid[j + 1][i + 1]
            v01 = outer_grid[j + 1][i]
            if side > 0:
                bm.faces.new((v00, v01, v11, v10))
            else:
                bm.faces.new((v00, v10, v11, v01))
            # Inner faces
            u00 = inner_grid[j][i]
            u10 = inner_grid[j][i + 1]
            u11 = inner_grid[j + 1][i + 1]
            u01 = inner_grid[j + 1][i]
            if side > 0:
                bm.faces.new((u00, u10, u11, u01))
            else:
                bm.faces.new((u00, u01, u11, u10))

    # Perimeter rim faces
    for i in range(nx - 1):
        # Bottom edge j=0
        bm.faces.new((outer_grid[0][i], outer_grid[0][i + 1], inner_grid[0][i + 1], inner_grid[0][i]))
        # Top edge j=nz-1
        bm.faces.new((outer_grid[-1][i + 1], outer_grid[-1][i], inner_grid[-1][i], inner_grid[-1][i + 1]))
    for j in range(nz - 1):
        # Rear edge i=0
        bm.faces.new((outer_grid[j + 1][0], outer_grid[j][0], inner_grid[j][0], inner_grid[j + 1][0]))
        # Front edge i=nx-1
        bm.faces.new((outer_grid[j][nx - 1], outer_grid[j + 1][nx - 1], inner_grid[j + 1][nx - 1], inner_grid[j][nx - 1]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(mat)
    link_to_col(obj, col)

    # Add perimeter armor bolts as one merged bmesh for efficiency
    if add_bolts and bolt_mat is not None:
        bmesh_bolts = bmesh.new()
        bolt_pts = []
        # Top & bottom rows of bolts
        n_bx = max(3, int((x1 - x0) / 0.24) + 1)
        for bi in range(n_bx):
            bx = x0 + 0.045 + (x1 - x0 - 0.09) * bi / max(1, n_bx - 1)
            bolt_pts.append((bx, z0 + 0.04, y_rows[0] + offset_out + thickness))
            bolt_pts.append((bx, z1 - 0.04, y_rows[-1] + offset_out + thickness))
        # Left & right vertical edges
        n_bz = max(2, int((z1 - z0) / 0.24))
        for bj in range(1, n_bz):
            t = bj / n_bz
            bz = z0 + (z1 - z0) * t
            # interpolate y_row
            fidx = t * (nz - 1)
            idx0 = min(nz - 2, int(fidx))
            frac = fidx - idx0
            by = y_rows[idx0] * (1 - frac) + y_rows[idx0 + 1] * frac + offset_out + thickness
            bolt_pts.append((x0 + 0.045, bz, by))
            bolt_pts.append((x1 - 0.045, bz, by))

        for bx, bz, by_abs in bolt_pts:
            ret = bmesh.ops.create_cone(
                bmesh_bolts,
                cap_ends=True,
                segments=6,
                radius1=0.011,
                radius2=0.009,
                depth=0.012,
            )
            rot = Matrix.Rotation(math.radians(90 if side < 0 else -90), 4, "X")
            trans = Matrix.Translation((bx, side * (by_abs + 0.004), bz))
            bmesh.ops.transform(bmesh_bolts, matrix=trans @ rot, verts=ret["verts"])

        bm_mesh = bpy.data.meshes.new(name + "_Bolts")
        bmesh_bolts.to_mesh(bm_mesh)
        bmesh_bolts.free()
        b_obj = bpy.data.objects.new(name + "_Bolts", bm_mesh)
        b_obj.data.materials.append(bolt_mat)
        link_to_col(b_obj, col)

    return obj, y_rows, zs


def add_contoured_side_decal(name, bvh, x0, x1, z0, z1, side, offset_out, mat, col, nz=6):
    """Creates a flush UV-mapped decal quad strip hugging the side armor plate."""
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    zs = [z0 + (z1 - z0) * j / (nz - 1) for j in range(nz)]
    y_rows = []
    for z in zs:
        ys = [abs(ray_side_y(bvh, x0 + (x1 - x0) * k / 4.0, z, side, 0.94)) for k in range(5)]
        y_rows.append(max(ys) + offset_out)

    grid = []
    for j, z in enumerate(zs):
        y = side * y_rows[j]
        v_rear = bm.verts.new((x0, y, z))
        v_front = bm.verts.new((x1, y, z))
        grid.append((v_rear, v_front))

    for j in range(nz - 1):
        v0 = j / (nz - 1)
        v1 = (j + 1) / (nz - 1)
        vr0, vf0 = grid[j]
        vr1, vf1 = grid[j + 1]
        if side < 0:
            # Right side (-Y): viewer looking toward +Y sees rear (x0) on LEFT (u=0), front (x1) on RIGHT (u=1)
            f = bm.faces.new((vr0, vf0, vf1, vr1))
            uvs = [(0.0, v0), (1.0, v0), (1.0, v1), (0.0, v1)]
        else:
            # Left side (+Y): viewer looking toward -Y sees front (x1) on LEFT (u=0), rear (x0) on RIGHT (u=1)
            f = bm.faces.new((vf0, vr0, vr1, vf1))
            uvs = [(0.0, v0), (1.0, v0), (1.0, v1), (0.0, v1)]
        for loop, uv in zip(f.loops, uvs):
            loop[uv_layer].uv = uv

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(mat)
    link_to_col(obj, col)
    return obj


def add_flat_decal_x(name, x_pos, y0, y1, z0, z1, facing_plus_x, mat, col):
    """Creates a crisp UV-mapped rectangular plate/decal facing +X or -X."""
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    v00 = bm.verts.new((x_pos, y0, z0))
    v10 = bm.verts.new((x_pos, y1, z0))
    v11 = bm.verts.new((x_pos, y1, z1))
    v01 = bm.verts.new((x_pos, y0, z1))
    if facing_plus_x:
        # Looking from +X toward -X: -Y (y0) is LEFT (u=0), +Y (y1) is RIGHT (u=1)
        f = bm.faces.new((v00, v10, v11, v01))
        uvs = [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]
    else:
        # Looking from -X toward +X: +Y (y1) is LEFT (u=0), -Y (y0) is RIGHT (u=1)
        f = bm.faces.new((v10, v00, v01, v11))
        uvs = [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]
    for loop, uv in zip(f.loops, uvs):
        loop[uv_layer].uv = uv
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(mat)
    link_to_col(obj, col)
    return obj


def build_van():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=BASE_GLB)

    veh_col = bpy.data.collections.new("VEH07_Armored_Van")
    bpy.context.scene.collection.children.link(veh_col)

    # Move all imported objects into VEH07_Armored_Van
    for obj in list(bpy.data.objects):
        link_to_col(obj, veh_col)

    # Remove original blank license plates to avoid Z-fighting
    for pname in ["License_Plate_0", "License_Plate_1"]:
        pobj = bpy.data.objects.get(pname)
        if pobj:
            bpy.data.objects.remove(pobj, do_unlink=True)

    # --- 1. UPGRADE BASE MATERIALS TO PHOTOREALISTIC ARMORED CIT PBR ---
    mat_body = make_pbr_mat(
        "Body",
        base_color=(0.052, 0.058, 0.068),  # Tactical matte charcoal / gunmetal grey
        metallic=0.42,
        roughness=0.38,
        clearcoat=0.12,
        bump_scale=180.0,
        bump_strength=0.04,
    )
    mat_armor_plate = make_pbr_mat(
        "Armor_Steel_Plate",
        base_color=(0.036, 0.042, 0.050),  # Slightly darker heavy bolted steel plate
        metallic=0.58,
        roughness=0.40,
        clearcoat=0.06,
        bump_scale=220.0,
        bump_strength=0.06,
    )
    mat_black_steel = make_pbr_mat(
        "Heavy_Black_Steel",
        base_color=(0.012, 0.013, 0.016),  # Powder-coated tactical black steel bullbar/guards
        metallic=0.62,
        roughness=0.42,
        bump_scale=260.0,
        bump_strength=0.07,
    )
    mat_bolt_steel = make_pbr_mat(
        "Bolt_Gunmetal",
        base_color=(0.24, 0.26, 0.29),
        metallic=0.88,
        roughness=0.28,
    )
    mat_navy_stripe = make_pbr_mat(
        "Tactical_Navy_Stripe",
        base_color=(0.015, 0.035, 0.105),  # Deep tactical dark navy
        metallic=0.22,
        roughness=0.34,
        clearcoat=0.18,
    )
    mat_ballistic_glass = make_pbr_mat(
        "Ballistic_Glass",
        base_color=(0.02, 0.035, 0.038),
        metallic=0.15,
        roughness=0.04,
        clearcoat=0.85,
        transmission=0.18,
        ior=1.52,
    )
    mat_amber_led = make_pbr_mat(
        "Amber_LED_Emitter",
        base_color=(1.0, 0.52, 0.02),
        metallic=0.0,
        roughness=0.15,
        emission=(1.0, 0.48, 0.02),
        emission_strength=14.0,
    )
    mat_amber_lens = make_pbr_mat(
        "Amber_Lens_Dome",
        base_color=(0.95, 0.45, 0.03),
        metallic=0.0,
        roughness=0.08,
        clearcoat=0.9,
        transmission=0.72,
        ior=1.49,
    )
    mat_rubber_pad = make_pbr_mat(
        "Heavy_Rubber_Pad",
        base_color=(0.022, 0.022, 0.024),
        metallic=0.0,
        roughness=0.84,
        bump_scale=300.0,
        bump_strength=0.10,
    )

    # Upgrade existing base materials in-place
    make_pbr_mat("Black_Plastic", (0.025, 0.027, 0.030), metallic=0.10, roughness=0.58, bump_scale=240, bump_strength=0.04)
    make_pbr_mat("Grey_Plastic", (0.055, 0.060, 0.066), metallic=0.18, roughness=0.52, bump_scale=200, bump_strength=0.04)
    make_pbr_mat("Light_Grey_Plastic", (0.14, 0.15, 0.16), metallic=0.25, roughness=0.45)
    make_pbr_mat("Body_Glass", (0.018, 0.030, 0.034), metallic=0.12, roughness=0.04, clearcoat=0.85, transmission=0.20, ior=1.52)
    make_pbr_mat("Tire", (0.014, 0.014, 0.016), metallic=0.0, roughness=0.80, bump_scale=320, bump_strength=0.12)
    make_pbr_mat("Steel_Wheel", (0.032, 0.035, 0.040), metallic=0.85, roughness=0.30)
    make_pbr_mat("Chrome_Satin", (0.55, 0.57, 0.60), metallic=0.94, roughness=0.20)
    make_pbr_mat("Steel", (0.30, 0.32, 0.35), metallic=0.88, roughness=0.32)
    make_pbr_mat("Reflector", (0.82, 0.84, 0.86), metallic=0.95, roughness=0.08)
    make_pbr_mat("Lens_Clear", (0.92, 0.95, 0.98), metallic=0.0, roughness=0.05, transmission=0.88, ior=1.50)
    make_pbr_mat("Lens_Red", (0.55, 0.02, 0.02), metallic=0.0, roughness=0.10, transmission=0.65, ior=1.50)
    make_pbr_mat("Lens_Amber", (0.85, 0.35, 0.02), metallic=0.0, roughness=0.10, transmission=0.65, ior=1.50)
    make_pbr_mat("Lamp_White", (0.98, 0.96, 0.90), metallic=0.0, roughness=0.15, emission=(1.0, 0.95, 0.85), emission_strength=3.5)
    make_pbr_mat("Lamp_Amber", (0.95, 0.42, 0.03), metallic=0.0, roughness=0.15, emission=(1.0, 0.45, 0.02), emission_strength=2.5)
    make_pbr_mat("Lamp_Red", (0.80, 0.04, 0.02), metallic=0.0, roughness=0.15, emission=(0.9, 0.04, 0.02), emission_strength=1.5)

    # Build BVH for exact surface snapping
    body_objs = [o for o in [
        bpy.data.objects.get("Body"),
        bpy.data.objects.get("Door_Left_0"),
        bpy.data.objects.get("Door_Right_0"),
        bpy.data.objects.get("Door_Rear_0"),
        bpy.data.objects.get("Door_Rear_1"),
        bpy.data.objects.get("Door_Front_0"),
    ] if o is not None]
    bvh = build_combined_bvh(body_objs)

    # --- 2. BOLTED STEEL SIDE-ARMOR PLATES & DARK NAVY ACCENT STRIPE ---
    for side_idx, side in enumerate([-1.0, 1.0]):
        s_tag = "R" if side < 0 else "L"
        # Cargo side upper & lower bolted steel armor panels (3 distinct vertical armor sections!)
        sections = [
            ("Rear", -2.58, -1.55),
            ("Mid", -1.52, -0.45),
            ("Front", -0.42, 0.62),
        ]
        for sec_name, x0, x1 in sections:
            # Lower-mid armor plate (above rear wheel arch cleanly at Z=0.84..1.48)
            add_contoured_side_plate(
                f"SideArmor_Low_{sec_name}_{s_tag}", bvh,
                x0, x1, 0.84, 1.48, side,
                offset_out=0.008, thickness=0.018,
                mat=mat_armor_plate, col=veh_col, nx=5, nz=4,
                add_bolts=True, bolt_mat=mat_bolt_steel
            )
            # Upper armor plate (Z=1.51..2.22, tapers cleanly with roof side wall)
            add_contoured_side_plate(
                f"SideArmor_Up_{sec_name}_{s_tag}", bvh,
                x0, x1, 1.51, 2.22, side,
                offset_out=0.008, thickness=0.016,
                mat=mat_armor_plate, col=veh_col, nx=5, nz=4,
                add_bolts=True, bolt_mat=mat_bolt_steel
            )

        # Cab door lower bolted armor plate (X=0.78..1.70, Z=0.76..1.34)
        add_contoured_side_plate(
            f"CabDoor_Armor_{s_tag}", bvh,
            0.78, 1.70, 0.76, 1.34, side,
            offset_out=0.006, thickness=0.015,
            mat=mat_armor_plate, col=veh_col, nx=4, nz=4,
            add_bolts=True, bolt_mat=mat_bolt_steel
        )

        # Heavy-duty side step / armored running board under cab doors & mid skirt
        step_y = side * 1.01
        add_box(f"RunningBoard_{s_tag}", (0.10, step_y, 0.30), (2.55, 0.14, 0.045), mat_black_steel, veh_col, bevel_width=0.006)
        for bx in [-1.0, -0.2, 0.6, 1.25]:
            add_box(f"RunningBoard_Brk_{s_tag}_{bx:.1f}", (bx, side * 0.90, 0.31), (0.06, 0.22, 0.05), mat_black_steel, veh_col)

        # --- 3. SIDE ARMORED VIEWPORTS & GUN-PORTS ---
        for vp_i, vx in enumerate([-0.08, -1.25]):
            # Viewport at Z=1.78..1.98 (upper armored panel)
            vy_top = abs(ray_side_y(bvh, vx, 2.02, side, 0.88)) + 0.025
            vy_bot = abs(ray_side_y(bvh, vx, 1.82, side, 0.91)) + 0.025
            vy_mid = (vy_top + vy_bot) * 0.5
            tilt = math.atan2(vy_bot - vy_top, 0.20) * side  # matches wall taper

            # Outer heavy steel frame
            add_box(f"Viewport_Frame_{s_tag}_{vp_i}", (vx, side * (vy_mid + 0.012), 1.92),
                    (0.42, 0.042, 0.22), mat_black_steel, veh_col, rot_euler=(tilt, 0, 0), bevel_width=0.006)
            # Inner recessed ballistic glass pane
            add_box(f"Viewport_Glass_{s_tag}_{vp_i}", (vx, side * (vy_mid + 0.024), 1.92),
                    (0.34, 0.022, 0.13), mat_ballistic_glass, veh_col, rot_euler=(tilt, 0, 0))
            # Armored visor lip over viewport
            add_box(f"Viewport_Visor_{s_tag}_{vp_i}", (vx, side * (vy_top + 0.022), 2.03),
                    (0.44, 0.055, 0.022), mat_black_steel, veh_col, rot_euler=(tilt, 0, 0))

            # Circular/octagonal armored gun-port firing hatch below viewport (Z=1.58)
            gy = abs(ray_side_y(bvh, vx, 1.66, side, 0.93)) + 0.026
            # Outer ring
            add_cylinder(f"GunPort_Ring_{s_tag}_{vp_i}",
                         (vx, side * (gy - 0.01), 1.66), (vx, side * (gy + 0.028), 1.66),
                         0.072, mat_black_steel, veh_col, segments=16)
            # Inner gun-port cover plate + hinge pin
            add_cylinder(f"GunPort_Cap_{s_tag}_{vp_i}",
                         (vx, side * (gy + 0.022), 1.66), (vx, side * (gy + 0.036), 1.66),
                         0.052, mat_armor_plate, veh_col, segments=16)
            add_box(f"GunPort_Hinge_{s_tag}_{vp_i}", (vx + 0.055, side * (gy + 0.028), 1.70),
                    (0.035, 0.025, 0.035), mat_bolt_steel, veh_col)

        # Cab door gun-port hatch
        cgy = abs(ray_side_y(bvh, 1.24, 1.46, side, 0.98)) + 0.016
        add_box(f"CabGunPort_{s_tag}", (1.24, side * cgy, 1.46), (0.14, 0.036, 0.14), mat_black_steel, veh_col, bevel_width=0.005)
        add_cylinder(f"CabGunPort_Cap_{s_tag}",
                     (1.24, side * (cgy + 0.005), 1.46), (1.24, side * (cgy + 0.024), 1.46),
                     0.042, mat_bolt_steel, veh_col, segments=12)

        # Heavy external armored door hinges on cab door
        for hz in [1.02, 1.42]:
            hy = abs(ray_side_y(bvh, 1.72, hz, side, 0.98)) + 0.015
            add_box(f"CabHinge_{s_tag}_{hz:.2f}", (1.72, side * hy, hz), (0.09, 0.036, 0.045), mat_black_steel, veh_col, bevel_width=0.004)

    # --- 4. HEAVY-DUTY BLACK STEEL FRONT BULLBAR / PUSH BUMPER & HEADLIGHT GUARDS ---
    # Vertical heavy push-bumper uprights (Y = ±0.42, cleanly framing center license plate!)
    for side in [-1.0, 1.0]:
        s_tag = "R" if side < 0 else "L"
        uy = side * 0.44
        # Main vertical upright beam
        add_box(f"Bullbar_Upright_{s_tag}", (3.11, uy, 0.78), (0.13, 0.075, 0.84), mat_black_steel, veh_col, bevel_width=0.008)
        # Heavy rubber push pad bolted to front face of upright
        add_box(f"Bullbar_Pad_{s_tag}", (3.185, uy, 0.78), (0.045, 0.068, 0.74), mat_rubber_pad, veh_col, bevel_width=0.006)
        # Rear mounting gussets tying upright solidly into bumper/chassis
        add_box(f"Bullbar_MountLow_{s_tag}", (2.94, uy, 0.44), (0.30, 0.06, 0.10), mat_black_steel, veh_col)
        add_box(f"Bullbar_MountUp_{s_tag}", (2.96, uy, 0.92), (0.24, 0.05, 0.07), mat_black_steel, veh_col)

        # Diagonal side wing tubes wrapping toward headlights
        add_cylinder(f"Bullbar_WingLow_{s_tag}", (3.12, uy, 0.56), (2.95, side * 0.94, 0.58), 0.034, mat_black_steel, veh_col, segments=16)
        add_cylinder(f"Bullbar_WingTop_{s_tag}", (3.08, uy, 1.12), (2.86, side * 0.94, 1.12), 0.028, mat_black_steel, veh_col, segments=16)
        add_cylinder(f"Bullbar_WingVert_{s_tag}", (2.95, side * 0.94, 0.58), (2.86, side * 0.94, 1.12), 0.026, mat_black_steel, veh_col, segments=16)
        # Tie-back bracket into front fender so outer wing never floats
        add_cylinder(f"Bullbar_WingTie_{s_tag}", (2.86, side * 0.94, 0.85), (2.68, side * 0.90, 0.85), 0.022, mat_black_steel, veh_col, segments=12)

        # Protective Steel Mesh Headlight Guards (wrapping Y=±0.54..±0.94, Z=0.76..1.12)
        # Outer perimeter frame bars
        p_in_b = Vector((3.04, side * 0.54, 0.77))
        p_out_b = Vector((2.88, side * 0.94, 0.77))
        p_in_t = Vector((3.01, side * 0.54, 1.12))
        p_out_t = Vector((2.85, side * 0.94, 1.12))
        add_cylinder(f"HLGuard_Bot_{s_tag}", p_in_b, p_out_b, 0.014, mat_black_steel, veh_col, segments=10)
        add_cylinder(f"HLGuard_Top_{s_tag}", p_in_t, p_out_t, 0.014, mat_black_steel, veh_col, segments=10)
        add_cylinder(f"HLGuard_In_{s_tag}", p_in_b, p_in_t, 0.014, mat_black_steel, veh_col, segments=10)
        add_cylinder(f"HLGuard_Out_{s_tag}", p_out_b, p_out_t, 0.014, mat_black_steel, veh_col, segments=10)
        # Horizontal mesh wire bars
        for hz_t in [0.20, 0.40, 0.60, 0.80]:
            pa = p_in_b.lerp(p_in_t, hz_t)
            pb = p_out_b.lerp(p_out_t, hz_t)
            add_cylinder(f"HLGuard_H_{s_tag}_{hz_t:.2f}", pa, pb, 0.0065, mat_black_steel, veh_col, segments=8)
        # Vertical mesh wire bars
        for vy_t in [0.20, 0.40, 0.60, 0.80]:
            pa = p_in_b.lerp(p_out_b, vy_t)
            pb = p_in_t.lerp(p_out_t, vy_t)
            add_cylinder(f"HLGuard_V_{s_tag}_{vy_t:.2f}", pa, pb, 0.0065, mat_black_steel, veh_col, segments=8)

    # Center bullbar crossbars (leaving Z=0.35..0.52 clean for front plate!)
    add_box("Bullbar_MainBeam", (3.11, 0.0, 0.58), (0.09, 0.96, 0.09), mat_black_steel, veh_col, bevel_width=0.008)
    add_cylinder("Bullbar_TopTube", (3.08, -0.45, 1.12), (3.08, 0.45, 1.12), 0.030, mat_black_steel, veh_col, segments=16)
    add_cylinder("Bullbar_MidBar1", (3.09, -0.44, 0.78), (3.09, 0.44, 0.78), 0.020, mat_black_steel, veh_col, segments=12)
    add_cylinder("Bullbar_MidBar2", (3.09, -0.44, 0.95), (3.09, 0.44, 0.95), 0.020, mat_black_steel, veh_col, segments=12)
    # Lower angled steel skid plate under front bumper
    add_box("Front_SkidPlate", (2.94, 0.0, 0.28), (0.34, 0.88, 0.035), mat_armor_plate, veh_col, rot_euler=(0, math.radians(-22), 0), bevel_width=0.004)

    # --- 5. ARMORED WINDSHIELD FRAME WITH RECESSED BALLISTIC GLASS ---
    # Windshield sits from bottom (X=2.12, Z=1.42) to top (X=1.54, Z=2.04), Y=-0.84..+0.84
    ws_bot = Vector((2.11, 0.0, 1.43))
    ws_top = Vector((1.54, 0.0, 2.04))
    ws_vec = ws_top - ws_bot
    ws_len = ws_vec.length
    ws_mid = (ws_bot + ws_top) * 0.5
    # Pitch angle of windshield plane around Y axis
    ws_pitch = math.atan2(ws_bot.x - ws_top.x, ws_top.z - ws_bot.z)  # ~43 deg

    # Central heavy vertical ballistic steel pillar dividing windshield into twin armored panes
    add_box("Windshield_CenterMullion", ws_mid + Vector((0.025, 0.0, 0.01)),
            (0.065, 0.095, ws_len + 0.06), mat_armor_plate, veh_col, rot_euler=(0, -ws_pitch, 0), bevel_width=0.006)
    # Left & Right A-pillar heavy armored surround frames
    for side in [-1.0, 1.0]:
        s_tag = "R" if side < 0 else "L"
        add_box(f"Windshield_SideFrame_{s_tag}", ws_mid + Vector((0.02, side * 0.81, 0.01)),
                (0.075, 0.085, ws_len + 0.06), mat_armor_plate, veh_col, rot_euler=(0, -ws_pitch, 0), bevel_width=0.006)
    # Bottom armored windshield cowl sill
    add_box("Windshield_BotSill", (2.11, 0.0, 1.43), (0.09, 1.72, 0.075), mat_armor_plate, veh_col, rot_euler=(0, -ws_pitch, 0), bevel_width=0.006)
    # Top armored sun visor / brow above windshield (like ref_2 & ref_3!)
    add_box("Windshield_TopBrow", (1.58, 0.0, 2.07), (0.28, 1.68, 0.11), mat_armor_plate, veh_col, rot_euler=(0, math.radians(14), 0), bevel_width=0.010)
    # Visor livery strip "M23 CIT • ARMORED" flush on front face of brow
    mat_visor = make_image_mat("Mat_Livery_Visor", os.path.join(TEX_DIR, "livery_visor.png"), metallic=0.15, roughness=0.32)
    v_decal = add_flat_decal_x("Visor_Decal", 0.0, -0.76, 0.76, -0.045, 0.045, True, mat_visor, veh_col)
    brow_ang = math.radians(14)
    # Offset along rotated +X normal of Windshield_TopBrow (center 1.58, 0, 2.07; half-thickness X = 0.142)
    v_decal.location = (1.58 + 0.143 * math.cos(brow_ang), 0.0, 2.07 - 0.143 * math.sin(brow_ang))
    v_decal.rotation_euler = (0, brow_ang, 0)

    # Heavy-duty windshield wiper arms
    for wy in [-0.42, 0.32]:
        add_cylinder(f"Wiper_Arm_{wy:.2f}", (2.14, wy, 1.44), (1.84, wy + 0.18, 1.76), 0.009, mat_black_steel, veh_col, segments=8)
        add_cylinder(f"Wiper_Blade_{wy:.2f}", (1.96, wy + 0.08, 1.63), (1.72, wy + 0.28, 1.88), 0.010, mat_rubber_pad, veh_col, segments=8)

    # --- 6. ROOF-MOUNTED AMBER LED SECURITY LIGHTBAR + DUAL WHIP COMMS ANTENNAS ---
    rz_front = ray_roof_z(bvh, 0.95, 0.0, 2.55)
    # Mounting feet bolted solidly into the roof (sunk 3cm into roof so zero gap!)
    for side in [-1.0, 1.0]:
        add_box(f"Lightbar_Foot_{side:+.0f}", (0.98, side * 0.56, rz_front + 0.025),
                (0.22, 0.08, 0.09), mat_black_steel, veh_col, bevel_width=0.005)
    # Main lightbar aluminum chassis
    lb_z = rz_front + 0.095
    add_box("Lightbar_Base", (0.98, 0.0, lb_z - 0.018), (0.26, 1.32, 0.042), mat_black_steel, veh_col, bevel_width=0.006)
    add_box("Lightbar_CenterCap", (0.98, 0.0, lb_z + 0.024), (0.25, 0.26, 0.068), mat_black_steel, veh_col, bevel_width=0.008)
    # Left & Right translucent amber domes + internal glowing amber LED pods
    for side in [-1.0, 1.0]:
        add_box(f"Lightbar_Dome_{side:+.0f}", (0.98, side * 0.39, lb_z + 0.024),
                (0.24, 0.52, 0.066), mat_amber_lens, veh_col, bevel_width=0.012)
        for pod_y in [0.22, 0.38, 0.54]:
            add_box(f"Lightbar_LED_{side:+.0f}_{pod_y:.2f}", (0.98, side * pod_y, lb_z + 0.022),
                    (0.14, 0.11, 0.038), mat_amber_led, veh_col)

    # Armored Roof Escape Hatch / AC Shroud (mid roof)
    rz_mid = ray_roof_z(bvh, -0.45, 0.0, 2.58)
    add_box("Roof_ArmorUnit", (-0.45, 0.0, rz_mid + 0.07), (1.35, 1.02, 0.16), mat_armor_plate, veh_col, bevel_width=0.018)
    add_box("Roof_ArmorUnit_Trim", (-0.45, 0.0, rz_mid + 0.14), (1.15, 0.86, 0.04), mat_black_steel, veh_col, bevel_width=0.008)

    # Dual Whip Comms Antennas (rear roof corners, bolted on heavy spring mounts)
    for side in [-1.0, 1.0]:
        s_tag = "R" if side < 0 else "L"
        az = ray_roof_z(bvh, -2.18, side * 0.58, 2.58)
        # Mounting base + spring coil
        add_cylinder(f"Ant_Base_{s_tag}", (-2.18, side * 0.58, az - 0.02), (-2.18, side * 0.58, az + 0.08),
                     0.028, mat_black_steel, veh_col, segments=12)
        add_cylinder(f"Ant_Spring_{s_tag}", (-2.18, side * 0.58, az + 0.08), (-2.20, side * 0.58, az + 0.16),
                     0.016, mat_bolt_steel, veh_col, segments=12)
        # Tapering comms whip (with subtle rearward rake)
        add_cylinder(f"Ant_Whip_{s_tag}", (-2.20, side * 0.58, az + 0.16), (-2.38, side * 0.59, az + 1.12),
                     0.007, mat_black_steel, veh_col, segments=10, r2=0.0025)

    # --- 7. HEAVY REAR VAULT LOCKING BARS ---
    rx = ray_rear_x(bvh, 0.0, 1.5, -2.78)
    for side in [-1.0, 1.0]:
        s_tag = "R" if side < 0 else "L"
        vy = side * 0.17
        # Heavy vertical steel locking rod
        add_cylinder(f"VaultBar_{s_tag}", (rx - 0.045, vy, 0.68), (rx - 0.045, vy, 2.34),
                     0.018, mat_black_steel, veh_col, segments=12)
        # Upper, mid, lower keeper brackets bolted into rear door
        for kz in [0.74, 1.48, 2.28]:
            add_box(f"VaultKeeper_{s_tag}_{kz:.2f}", (rx - 0.025, vy, kz), (0.07, 0.07, 0.055), mat_armor_plate, veh_col, bevel_width=0.004)
        # Heavy external rear vault hinges
        for hz in [0.72, 1.50, 2.24]:
            add_box(f"RearHinge_{s_tag}_{hz:.2f}", (rx - 0.02, side * 0.80, hz), (0.065, 0.09, 0.06), mat_black_steel, veh_col, bevel_width=0.005)
    # Central armored vault padlock shroud & lever bar
    add_box("Vault_LockShroud", (rx - 0.04, 0.0, 1.32), (0.09, 0.44, 0.18), mat_black_steel, veh_col, bevel_width=0.006)
    add_box("Vault_Handle", (rx - 0.085, -0.05, 1.32), (0.03, 0.24, 0.035), mat_bolt_steel, veh_col, bevel_width=0.004)

    # --- 8. FLUSH-MOUNTED PIL LIVERY DECALS & ZIMBABWE PLATES ("AEH 4829") ---
    mat_side_livery = make_image_mat("Mat_Livery_Side", os.path.join(TEX_DIR, "livery_side.png"), metallic=0.14, roughness=0.34, use_alpha=True)
    mat_door_livery = make_image_mat("Mat_Livery_Door", os.path.join(TEX_DIR, "livery_door.png"), metallic=0.14, roughness=0.34, use_alpha=True)
    mat_plate_front = make_image_mat("Mat_Plate_Front", os.path.join(TEX_DIR, "plate_front_white.png"), metallic=0.15, roughness=0.25)
    mat_plate_rear = make_image_mat("Mat_Plate_Rear", os.path.join(TEX_DIR, "plate_rear_yellow.png"), metallic=0.15, roughness=0.25)

    for side in [-1.0, 1.0]:
        s_tag = "R" if side < 0 else "L"
        # Cargo side livery flush on top of the lower/mid bolted steel armor plates (offset_out=0.029 sits 3mm proud of 0.026 plate)
        add_contoured_side_decal(
            f"Decal_SideLivery_{s_tag}", bvh,
            -2.46, 0.52, 0.86, 1.55, side,
            offset_out=0.030, mat=mat_side_livery, col=veh_col, nz=6
        )
        # Cab door livery flush on cab door armor plate
        add_contoured_side_decal(
            f"Decal_DoorLivery_{s_tag}", bvh,
            0.84, 1.64, 0.80, 1.28, side,
            offset_out=0.025, mat=mat_door_livery, col=veh_col, nz=4
        )

    # Front Zimbabwe Plate "AEH 4829" (WHITE) — mounted on heavy steel backing plate centered on bullbar/bumper, 100% unobstructed!
    add_box("Front_Plate_Back", (3.125, 0.0, 0.43), (0.024, 0.56, 0.135), mat_black_steel, veh_col, bevel_width=0.004)
    add_flat_decal_x("Front_Plate_Face", 3.139, -0.265, 0.265, 0.372, 0.488, True, mat_plate_front, veh_col)

    # Rear Zimbabwe Plate "AEH 4829" (YELLOW) — mounted cleanly on left rear vault door
    rx_pl = ray_rear_x(bvh, 0.41, 0.62, -2.82)
    add_box("Rear_Plate_Back", (rx_pl - 0.015, 0.41, 0.625), (0.022, 0.55, 0.132), mat_black_steel, veh_col, bevel_width=0.004)
    add_flat_decal_x("Rear_Plate_Face", rx_pl - 0.028, 0.15, 0.67, 0.568, 0.682, False, mat_plate_rear, veh_col)

    # --- 9. VERIFY TIRE GROUNDING AT Z=0 ---
    bpy.context.view_layer.update()
    min_z = 1e9
    for obj in veh_col.objects:
        if obj.type == "MESH":
            for c in obj.bound_box:
                wz = (obj.matrix_world @ Vector(c)).z
                if wz < min_z:
                    min_z = wz
    if abs(min_z) > 1e-4:
        for obj in veh_col.objects:
            if obj.parent is None:
                obj.location.z -= min_z
    print(f"Vehicle grounded at Z=0 (shifted by {-min_z:.5f}m)")

    # --- 10. EXPORT FINAL GLB (VEHICLE ONLY) ---
    bpy.ops.object.select_all(action="DESELECT")
    for obj in veh_col.objects:
        obj.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=OUT_GLB,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
    )
    print("Exported GLB:", OUT_GLB)

    # --- 11. BUILD HARARE ASPHALT GROUND, NISHITA SKY, CAMERA & CYCLES RENDER ---
    env_col = bpy.data.collections.new("Render_Environment")
    bpy.context.scene.collection.children.link(env_col)

    # Realistic Harare sun-baked weathered asphalt ground plane at Z=0
    bpy.ops.mesh.primitive_plane_add(size=120.0, location=(0.0, 0.0, 0.0))
    ground = bpy.context.active_object
    ground.name = "Harare_Asphalt_Ground"
    link_to_col(ground, env_col)

    mat_asphalt = bpy.data.materials.new("Harare_Asphalt")
    mat_asphalt.use_nodes = True
    nt = mat_asphalt.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    tc = nt.nodes.new("ShaderNodeTexCoord")

    # Fine aggregate noise + broad weathering patches
    n_fine = nt.nodes.new("ShaderNodeTexNoise")
    n_fine.inputs["Scale"].default_value = 95.0
    n_fine.inputs["Detail"].default_value = 10.0
    n_fine.inputs["Roughness"].default_value = 0.72

    n_macro = nt.nodes.new("ShaderNodeTexNoise")
    n_macro.inputs["Scale"].default_value = 3.2
    n_macro.inputs["Detail"].default_value = 5.0
    n_macro.inputs["Roughness"].default_value = 0.6

    mix_col = nt.nodes.new("ShaderNodeMixRGB")
    mix_col.inputs["Color1"].default_value = (0.030, 0.031, 0.034, 1.0)
    mix_col.inputs["Color2"].default_value = (0.068, 0.064, 0.060, 1.0)  # subtle warm Harare dust tint

    ramp_rough = nt.nodes.new("ShaderNodeValToRGB")
    ramp_rough.color_ramp.elements[0].position = 0.3
    ramp_rough.color_ramp.elements[0].color = (0.62, 0.62, 0.62, 1.0)
    ramp_rough.color_ramp.elements[1].position = 0.75
    ramp_rough.color_ramp.elements[1].color = (0.88, 0.88, 0.88, 1.0)

    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.25
    bump.inputs["Distance"].default_value = 0.008

    nt.links.new(tc.outputs["Object"], n_fine.inputs["Vector"])
    nt.links.new(tc.outputs["Object"], n_macro.inputs["Vector"])
    nt.links.new(n_macro.outputs["Fac"], mix_col.inputs["Fac"])
    nt.links.new(mix_col.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(n_fine.outputs["Fac"], ramp_rough.inputs["Fac"])
    nt.links.new(ramp_rough.outputs["Color"], bsdf.inputs["Roughness"])
    nt.links.new(n_fine.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    ground.data.materials.append(mat_asphalt)

    # Subtle painted yellow Harare road shoulder line in background for realism
    mat_road_line = make_pbr_mat("Road_Line_Yellow", (0.68, 0.50, 0.08), metallic=0.0, roughness=0.78, bump_scale=120, bump_strength=0.12)
    add_box("Road_Line", (0.0, -3.6, 0.002), (45.0, 0.14, 0.003), mat_road_line, env_col)

    # Nishita Sky Texture (sun_elevation = 32 deg)
    world = bpy.data.worlds.new("Harare_Sky")
    bpy.context.scene.world = world
    world.use_nodes = True
    wnt = world.node_tree
    wnt.nodes.clear()
    w_out = wnt.nodes.new("ShaderNodeOutputWorld")
    w_bg = wnt.nodes.new("ShaderNodeBackground")
    w_sky = wnt.nodes.new("ShaderNodeTexSky")
    w_sky.sky_type = "NISHITA"
    w_sky.sun_disc = True
    w_sky.sun_size = math.radians(0.55)
    w_sky.sun_intensity = 1.0
    w_sky.sun_elevation = math.radians(32.0)
    # Orient sun to illuminate the hero front-3/4 (+X, -Y) nicely with dramatic side shadow relief
    w_sky.sun_rotation = math.radians(125.0)
    w_sky.altitude = 1490.0  # Harare altitude (~1,490m!)
    w_sky.air_density = 1.0
    w_sky.dust_density = 1.2
    w_bg.inputs["Strength"].default_value = 0.14
    wnt.links.new(w_sky.outputs["Color"], w_bg.inputs["Color"])
    wnt.links.new(w_bg.outputs["Background"], w_out.inputs["Surface"])

    # Hero Front-3/4 Camera
    cam_data = bpy.data.cameras.new("Hero_Cam")
    cam_data.lens = 45.0
    cam_data.sensor_width = 36.0
    cam_data.clip_start = 0.1
    cam_data.clip_end = 500.0
    cam = bpy.data.objects.new("Hero_Cam", cam_data)
    cam.location = Vector((7.95, -6.15, 1.98))
    target = Vector((0.10, 0.0, 1.48))
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
    link_to_col(cam, env_col)
    bpy.context.scene.camera = cam

    # Cycles CPU settings
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 64
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.05
    scene.cycles.adaptive_min_samples = 16
    avail_denoisers = [e.identifier for e in scene.cycles.bl_rna.properties["denoiser"].enum_items]
    if "OPENIMAGEDENOISE" in avail_denoisers:
        scene.cycles.use_denoising = True
        scene.cycles.denoiser = "OPENIMAGEDENOISE"
    elif avail_denoisers:
        scene.cycles.use_denoising = True
        scene.cycles.denoiser = avail_denoisers[0]
    else:
        scene.cycles.use_denoising = False
    scene.cycles.max_bounces = 4
    scene.cycles.diffuse_bounces = 2
    scene.cycles.glossy_bounces = 2
    scene.cycles.transmission_bounces = 2
    scene.cycles.transparent_max_bounces = 4
    scene.cycles.caustics_reflective = False
    scene.cycles.caustics_refractive = False
    scene.cycles.sample_clamp_indirect = 5.0

    scene.view_settings.view_transform = "Filmic"
    scene.view_settings.look = "Medium High Contrast"
    scene.view_settings.exposure = -0.65

    scene.render.resolution_x = 1600
    scene.render.resolution_y = 900
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = OUT_RENDER

    print("Starting Cycles render (1600x900, 64 samples, OpenImageDenoise)...")
    bpy.ops.render.render(write_still=True)
    print("Render complete:", OUT_RENDER)


if __name__ == "__main__":
    build_van()
