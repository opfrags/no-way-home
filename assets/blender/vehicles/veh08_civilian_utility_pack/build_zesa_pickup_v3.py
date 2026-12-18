import bpy
import bmesh
import math
import mathutils
import os
from PIL import Image

TEX_DIR = "/tmp/veh_v3/zesa_pickup"
DAE_PATH = "/tmp/veh_v3/extra_glbs/gazebo_pickup/meshes/pickup.dae"
OUT_DIR = "/working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d/output/batch3_cars_v3"
GLB_PATH = os.path.join(OUT_DIR, "veh08_zesa_pickup.glb")
PREVIEW_PATH = os.path.join(OUT_DIR, "preview_veh08_zesa_pickup_v3.png")
os.makedirs(OUT_DIR, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def set_smooth_autosmooth(obj, angle_deg=38.0):
    if obj.type != 'MESH':
        return
    mesh = obj.data
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    mesh.use_auto_smooth = True
    mesh.auto_smooth_angle = math.radians(angle_deg)
    mesh.update()


def make_bsdf_mat(name, base_color=(0.8, 0.8, 0.8, 1.0), metallic=0.0, roughness=0.4,
                  clearcoat=0.0, clearcoat_roughness=0.05, specular=0.5, ior=1.45,
                  transmission=0.0, emission=None, emission_strength=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = base_color
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Clearcoat"].default_value = clearcoat
    bsdf.inputs["Clearcoat Roughness"].default_value = clearcoat_roughness
    bsdf.inputs["Specular"].default_value = specular
    bsdf.inputs["IOR"].default_value = ior
    bsdf.inputs["Transmission"].default_value = transmission
    if emission is not None:
        bsdf.inputs["Emission"].default_value = emission
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def make_galvanized_steel_mat():
    mat = bpy.data.materials.new(name="Galvanized_Steel")
    mat.use_nodes = True
    nt = mat.node_tree
    nodes = nt.nodes
    links = nt.links
    bsdf = nodes.get("Principled BSDF")

    tex_coord = nodes.new("ShaderNodeTexCoord")
    noise = nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 38.0
    noise.inputs["Detail"].default_value = 8.0
    noise.inputs["Roughness"].default_value = 0.65

    ramp_col = nodes.new("ShaderNodeValToRGB")
    ramp_col.color_ramp.elements[0].position = 0.30
    ramp_col.color_ramp.elements[0].color = (0.42, 0.45, 0.48, 1.0)
    ramp_col.color_ramp.elements[1].position = 0.72
    ramp_col.color_ramp.elements[1].color = (0.64, 0.67, 0.70, 1.0)

    ramp_r = nodes.new("ShaderNodeValToRGB")
    ramp_r.color_ramp.elements[0].position = 0.25
    ramp_r.color_ramp.elements[0].color = (0.24, 0.24, 0.24, 1.0)
    ramp_r.color_ramp.elements[1].position = 0.75
    ramp_r.color_ramp.elements[1].color = (0.40, 0.40, 0.40, 1.0)

    bump = nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.05
    bump.inputs["Distance"].default_value = 0.002

    links.new(tex_coord.outputs["Object"], noise.inputs["Vector"])
    links.new(noise.outputs["Fac"], ramp_col.inputs["Fac"])
    links.new(noise.outputs["Fac"], ramp_r.inputs["Fac"])
    links.new(noise.outputs["Fac"], bump.inputs["Height"])
    links.new(ramp_col.outputs["Color"], bsdf.inputs["Base Color"])
    links.new(ramp_r.outputs["Color"], bsdf.inputs["Roughness"])
    links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    bsdf.inputs["Metallic"].default_value = 0.88
    return mat


def make_toolchest_steel_mat():
    mat = bpy.data.materials.new(name="Dark_Steel_ToolChest")
    mat.use_nodes = True
    nt = mat.node_tree
    nodes = nt.nodes
    links = nt.links
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.045, 0.052, 0.062, 1.0)
    bsdf.inputs["Metallic"].default_value = 0.72
    bsdf.inputs["Roughness"].default_value = 0.38
    bsdf.inputs["Clearcoat"].default_value = 0.25

    tex_coord = nodes.new("ShaderNodeTexCoord")
    vor = nodes.new("ShaderNodeTexVoronoi")
    vor.inputs["Scale"].default_value = 95.0
    bump = nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.06
    bump.inputs["Distance"].default_value = 0.001
    links.new(tex_coord.outputs["Object"], vor.inputs["Vector"])
    links.new(vor.outputs["Distance"], bump.inputs["Height"])
    links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def make_image_decal_mat(name, img_path, use_alpha=True, roughness=0.14, clearcoat=0.85):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nodes = nt.nodes
    links = nt.links
    bsdf = nodes.get("Principled BSDF")

    tex = nodes.new("ShaderNodeTexImage")
    img = bpy.data.images.load(img_path)
    img.pack()
    tex.image = img
    tex.extension = 'CLIP'

    links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    if use_alpha:
        links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
        mat.blend_method = 'BLEND'
        mat.shadow_method = 'NONE'
    bsdf.inputs["Metallic"].default_value = 0.0
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Clearcoat"].default_value = clearcoat
    bsdf.inputs["Clearcoat Roughness"].default_value = 0.05
    return mat


def import_and_upgrade_truck(veh_col):
    bpy.ops.wm.collada_import(filepath=DAE_PATH)

    # Remove imported ambient light
    for obj in list(bpy.data.objects):
        if obj.type == 'LIGHT':
            bpy.data.objects.remove(obj, do_unlink=True)

    truck = bpy.data.objects["Truck"]
    # Move truck into vehicle collection
    for col in list(truck.users_collection):
        col.objects.unlink(truck)
    veh_col.objects.link(truck)

    # Apply transforms so truck is in clean world coordinates
    bpy.context.view_layer.objects.active = truck
    truck.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    truck.select_set(False)

    # Ground tires cleanly at Z = 0.0
    min_z = min(v.co.z for v in truck.data.vertices)
    if abs(min_z) > 1e-5:
        for v in truck.data.vertices:
            v.co.z -= min_z
        truck.data.update()
    print(f"Grounded Truck by {-min_z:.4f}m -> new min Z = {min(v.co.z for v in truck.data.vertices):.4f}")

    # Smooth shading with sharp crease preservation
    set_smooth_autosmooth(truck, angle_deg=38.0)

    # Upgrade Pickup material to crisp gloss white clearcoat automotive PBR
    mat_body = bpy.data.materials["Pickup"]
    nt = mat_body.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tex_diff = nt.nodes.new("ShaderNodeTexImage")
    img_diff = bpy.data.images.load(os.path.join(TEX_DIR, "pickup_zesa_diffuse.png"))
    img_diff.pack()
    tex_diff.image = img_diff

    tex_rough = nt.nodes.new("ShaderNodeTexImage")
    img_rough = bpy.data.images.load(os.path.join(TEX_DIR, "pickup_zesa_roughness.png"))
    img_rough.colorspace_settings.name = 'Non-Color'
    img_rough.pack()
    tex_rough.image = img_rough

    tex_metal = nt.nodes.new("ShaderNodeTexImage")
    img_metal = bpy.data.images.load(os.path.join(TEX_DIR, "pickup_zesa_metallic.png"))
    img_metal.colorspace_settings.name = 'Non-Color'
    img_metal.pack()
    tex_metal.image = img_metal

    nt.links.new(tex_diff.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(tex_rough.outputs["Color"], bsdf.inputs["Roughness"])
    nt.links.new(tex_metal.outputs["Color"], bsdf.inputs["Metallic"])
    bsdf.inputs["Clearcoat"].default_value = 0.95
    bsdf.inputs["Clearcoat Roughness"].default_value = 0.04
    bsdf.inputs["Specular"].default_value = 0.55

    # Upgrade Pickup_Wheels material (matte rubber tires + satin metallic rims + tread bump)
    mat_wheels = bpy.data.materials["Pickup_Wheels"]
    nt_w = mat_wheels.node_tree
    nt_w.nodes.clear()
    out_w = nt_w.nodes.new("ShaderNodeOutputMaterial")
    bsdf_w = nt_w.nodes.new("ShaderNodeBsdfPrincipled")
    nt_w.links.new(bsdf_w.outputs["BSDF"], out_w.inputs["Surface"])

    w_diff = nt_w.nodes.new("ShaderNodeTexImage")
    img_wd = bpy.data.images.load(os.path.join(TEX_DIR, "wheels_zesa_diffuse.png"))
    img_wd.pack()
    w_diff.image = img_wd

    w_rough = nt_w.nodes.new("ShaderNodeTexImage")
    img_wr = bpy.data.images.load(os.path.join(TEX_DIR, "wheels_zesa_roughness.png"))
    img_wr.colorspace_settings.name = 'Non-Color'
    img_wr.pack()
    w_rough.image = img_wr

    w_metal = nt_w.nodes.new("ShaderNodeTexImage")
    img_wm = bpy.data.images.load(os.path.join(TEX_DIR, "wheels_zesa_metallic.png"))
    img_wm.colorspace_settings.name = 'Non-Color'
    img_wm.pack()
    w_metal.image = img_wm

    w_bump = nt_w.nodes.new("ShaderNodeBump")
    w_bump.inputs["Strength"].default_value = 0.14
    w_bump.inputs["Distance"].default_value = 0.008

    nt_w.links.new(w_diff.outputs["Color"], bsdf_w.inputs["Base Color"])
    nt_w.links.new(w_rough.outputs["Color"], bsdf_w.inputs["Roughness"])
    nt_w.links.new(w_metal.outputs["Color"], bsdf_w.inputs["Metallic"])
    nt_w.links.new(w_diff.outputs["Color"], w_bump.inputs["Height"])
    nt_w.links.new(w_bump.outputs["Normal"], bsdf_w.inputs["Normal"])

    # Assign dedicated Dark_Reflective_Glass material to window/windshield/sunroof polygons
    mat_glass = make_bsdf_mat(
        "Dark_Reflective_Glass",
        base_color=(0.012, 0.018, 0.025, 1.0),
        metallic=0.05,
        roughness=0.02,
        clearcoat=1.0,
        clearcoat_roughness=0.01,
        specular=0.95,
        ior=1.52,
    )
    truck.data.materials.append(mat_glass)
    glass_mat_idx = len(truck.data.materials) - 1

    # Detect window polys via luminance on pickup_diffuse.jpg & upper-cab geometry bounds
    src_img = Image.open("/tmp/veh_v3/extra_glbs/gazebo_pickup/materials/textures/pickup_diffuse.jpg").convert("RGB")
    iw, ih = src_img.size
    uv_layer = truck.data.uv_layers.active.data
    glass_count = 0
    for p in truck.data.polygons:
        if p.material_index != 0:
            continue
        c = p.center
        # Cab windows/windshield/rear window/sunroof: z > 1.32, y in [-0.82, 1.25], |x| < 0.92 (excludes mirrors at |x|>0.95)
        if c.z > 1.32 and -0.82 < c.y < 1.26 and abs(c.x) < 0.92:
            uvs = [uv_layer[li].uv for li in p.loop_indices]
            u = sum(uv.x for uv in uvs) / len(uvs)
            v = sum(uv.y for uv in uvs) / len(uvs)
            px = int(max(0, min(iw - 1, u * iw)))
            py = int(max(0, min(ih - 1, (1.0 - v) * ih)))
            r, g, b = src_img.getpixel((px, py))
            lum = (r + g + b) / 3.0
            if lum < 68.0:
                p.material_index = glass_mat_idx
                glass_count += 1
    print(f"Assigned Dark_Reflective_Glass to {glass_count} window polygons")
    return truck


def create_shrinkwrapped_side_decal(name, truck, veh_col, mat, side_sign, y_min, y_max, z_min, z_max,
                                    subdiv_y=20, subdiv_z=10, offset=0.005):
    """
    Create a subdivided vertical plane outside the truck side (side_sign = +1 for +X, -1 for -X),
    UV-mapped cleanly left-to-right when viewed from outside, then shrinkwrap-projected onto Truck.
    """
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    veh_col.objects.link(obj)
    obj.data.materials.append(mat)

    bm = bmesh.new()
    x_start = side_sign * 1.15  # start just outside the side body

    verts_grid = []
    for iz in range(subdiv_z + 1):
        fz = iz / float(subdiv_z)
        z = z_min + fz * (z_max - z_min)
        row = []
        for iy in range(subdiv_y + 1):
            fy = iy / float(subdiv_y)
            # When viewing +X side from outside (+X looking toward -X): left is +Y (front), right is -Y (rear)
            # When viewing -X side from outside (-X looking toward +X): left is -Y (rear), right is +Y (front)
            if side_sign > 0:
                y = y_min + fy * (y_max - y_min)
            else:
                y = y_max - fy * (y_max - y_min)
            v = bm.verts.new((x_start, y, z))
            row.append((v, fy, fz))
        verts_grid.append(row)

    uv_layer = bm.loops.layers.uv.new("UVMap")
    for iz in range(subdiv_z):
        for iy in range(subdiv_y):
            v00, u00, w00 = verts_grid[iz][iy]
            v10, u10, w10 = verts_grid[iz][iy + 1]
            v11, u11, w11 = verts_grid[iz + 1][iy + 1]
            v01, u01, w01 = verts_grid[iz + 1][iy]
            if side_sign > 0:
                face = bm.faces.new((v00, v10, v11, v01))
                uvs = [(u00, w00), (u10, w10), (u11, w11), (u01, w01)]
            else:
                face = bm.faces.new((v00, v10, v11, v01))
                uvs = [(u00, w00), (u10, w10), (u11, w11), (u01, w01)]
            for loop, uv in zip(face.loops, uvs):
                loop[uv_layer].uv = uv

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    # Ensure normals point outward (+X for side_sign > 0, -X for side_sign < 0)
    if obj.data.polygons:
        avg_nx = sum(p.normal.x for p in obj.data.polygons) / len(obj.data.polygons)
        if avg_nx * side_sign < 0:
            obj.data.flip_normals()

    # Shrinkwrap project onto Truck along X axis
    mod = obj.modifiers.new(name="Shrinkwrap", type='SHRINKWRAP')
    mod.wrap_method = 'PROJECT'
    mod.use_project_x = True
    mod.use_project_y = False
    mod.use_project_z = False
    mod.use_positive_direction = (side_sign < 0)
    mod.use_negative_direction = (side_sign > 0)
    mod.target = truck
    mod.offset = offset

    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.modifier_apply(modifier=mod.name)
    obj.select_set(False)
    set_smooth_autosmooth(obj, 45.0)
    return obj


def add_livery_decals(truck, veh_col):
    mat_door = make_image_decal_mat("ZESA_Door_Livery", os.path.join(TEX_DIR, "zesa_door_decal.png"))
    mat_stripe = make_image_decal_mat("ZESA_Side_Stripe", os.path.join(TEX_DIR, "zesa_side_stripe.png"))
    mat_tail = make_image_decal_mat("ZESA_Tailgate_Livery", os.path.join(TEX_DIR, "zesa_tailgate_decal.png"))

    # Both front doors (+X and -X): crisp ZETDC / ZESA logo + bottom utility stripes
    for side_sign, tag in [(1, "R"), (-1, "L")]:
        # Door decal positioned cleanly BELOW door handle (handle is around Z=1.18..1.25)
        create_shrinkwrapped_side_decal(
            f"Decal_Door_{tag}", truck, veh_col, mat_door,
            side_sign=side_sign, y_min=-0.48, y_max=0.72, z_min=0.69, z_max=1.16,
            subdiv_y=24, subdiv_z=12, offset=0.006
        )
        # Mid-body continuation stripe (between door and rear wheel arch, stopping cleanly before wheel well)
        create_shrinkwrapped_side_decal(
            f"Decal_BedStripeFront_{tag}", truck, veh_col, mat_stripe,
            side_sign=side_sign, y_min=-1.36, y_max=-0.49, z_min=0.715, z_max=0.825,
            subdiv_y=14, subdiv_z=4, offset=0.006
        )
        # Rear quarter continuation stripe (behind rear wheel arch to taillight)
        create_shrinkwrapped_side_decal(
            f"Decal_BedStripeRear_{tag}", truck, veh_col, mat_stripe,
            side_sign=side_sign, y_min=-2.78, y_max=-2.26, z_min=0.715, z_max=0.825,
            subdiv_y=10, subdiv_z=4, offset=0.006
        )
        # Front fender continuation stripe (stopping cleanly before front wheel arch)
        create_shrinkwrapped_side_decal(
            f"Decal_FenderStripe_{tag}", truck, veh_col, mat_stripe,
            side_sign=side_sign, y_min=0.73, y_max=1.26, z_min=0.715, z_max=0.825,
            subdiv_y=10, subdiv_z=4, offset=0.006
        )

    # Tailgate decal (flat rear tailgate face at Y = -2.866)
    mesh = bpy.data.meshes.new("Decal_Tailgate")
    obj = bpy.data.objects.new("Decal_Tailgate", mesh)
    veh_col.objects.link(obj)
    obj.data.materials.append(mat_tail)
    bm = bmesh.new()
    y_tg = -2.874
    v0 = bm.verts.new((0.46, y_tg, 0.90))
    v1 = bm.verts.new((-0.46, y_tg, 0.90))
    v2 = bm.verts.new((-0.46, y_tg, 1.24))
    v3 = bm.verts.new((0.46, y_tg, 1.24))
    f = bm.faces.new((v0, v1, v2, v3))
    uv_l = bm.loops.layers.uv.new("UVMap")
    # Viewing from -Y looking toward +Y: left is -X, right is +X
    for loop, uv in zip(f.loops, [(1, 0), (0, 0), (0, 1), (1, 1)]):
        loop[uv_l].uv = uv
    bm.to_mesh(mesh)
    bm.free()


def add_license_plates(veh_col):
    mat_frame = make_bsdf_mat("Plate_Frame_Black", (0.025, 0.025, 0.028, 1.0), metallic=0.05, roughness=0.45)
    mat_bolt = make_bsdf_mat("Plate_Bolt_Steel", (0.75, 0.77, 0.80, 1.0), metallic=0.95, roughness=0.22)
    mat_front = make_image_decal_mat("Plate_Front_AET6024", os.path.join(TEX_DIR, "plate_front_aet6024.png"),
                                     use_alpha=False, roughness=0.22, clearcoat=0.6)
    mat_rear = make_image_decal_mat("Plate_Rear_AET6024", os.path.join(TEX_DIR, "plate_rear_aet6024.png"),
                                    use_alpha=False, roughness=0.22, clearcoat=0.6)

    def build_plate(name, mat_face, loc, rot_x, facing_y):
        w, h, d = 0.52, 0.122, 0.010
        # Black plastic frame
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc)
        frame = bpy.context.active_object
        frame.name = f"{name}_Frame"
        frame.scale = (w + 0.022, d, h + 0.020)
        frame.rotation_euler = (rot_x, 0.0, 0.0)
        bpy.ops.object.transform_apply(scale=True)
        for col in list(frame.users_collection):
            col.objects.unlink(frame)
        veh_col.objects.link(frame)
        frame.data.materials.append(mat_frame)

        # Textured plate face slightly proud of frame
        mesh = bpy.data.meshes.new(f"{name}_Face")
        face_obj = bpy.data.objects.new(f"{name}_Face", mesh)
        veh_col.objects.link(face_obj)
        face_obj.data.materials.append(mat_face)
        bm = bmesh.new()
        hw, hh = w / 2.0, h / 2.0
        dy = facing_y * (d / 2.0 + 0.002)
        if facing_y > 0:
            # Looking from +Y toward -Y: left is +X, right is -X
            verts = [
                bm.verts.new((hw, dy, -hh)),
                bm.verts.new((-hw, dy, -hh)),
                bm.verts.new((-hw, dy, hh)),
                bm.verts.new((hw, dy, hh)),
            ]
            uvs = [(0, 0), (1, 0), (1, 1), (0, 1)]
        else:
            # Looking from -Y toward +Y: left is -X, right is +X
            verts = [
                bm.verts.new((-hw, dy, -hh)),
                bm.verts.new((hw, dy, -hh)),
                bm.verts.new((hw, dy, hh)),
                bm.verts.new((-hw, dy, hh)),
            ]
            uvs = [(0, 0), (1, 0), (1, 1), (0, 1)]
        f = bm.faces.new(verts)
        uv_l = bm.loops.layers.uv.new("UVMap")
        for loop, uv in zip(f.loops, uvs):
            loop[uv_l].uv = uv
        bm.to_mesh(mesh)
        bm.free()
        face_obj.location = loc
        face_obj.rotation_euler = (rot_x, 0.0, 0.0)

        # Two tiny silver bolts
        for bx in (-0.19, 0.19):
            bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.0055, depth=0.006,
                                                location=(loc[0] + bx, loc[1] + facing_y * (d / 2.0 + 0.003), loc[2] + 0.042),
                                                rotation=(math.radians(90) + rot_x, 0, 0))
            bolt = bpy.context.active_object
            bolt.name = f"{name}_Bolt_{'L' if bx < 0 else 'R'}"
            for col in list(bolt.users_collection):
                col.objects.unlink(bolt)
            veh_col.objects.link(bolt)
            bolt.data.materials.append(mat_bolt)

    # Front bumper is at Y=2.695, Z=0.56 (after +0.007 ground shift -> Z=0.57)
    build_plate("Plate_Front", mat_front, loc=(0.0, 2.705, 0.565), rot_x=math.radians(4.5), facing_y=1.0)
    # Rear bumper is at Y=-2.946, Z=0.555
    build_plate("Plate_Rear", mat_rear, loc=(0.0, -2.956, 0.560), rot_x=math.radians(-3.5), facing_y=-1.0)


def add_tube(name, p1, p2, radius, mat, veh_col, sides=16):
    v1 = mathutils.Vector(p1)
    v2 = mathutils.Vector(p2)
    diff = v2 - v1
    length = diff.length
    mid = (v1 + v2) * 0.5
    bpy.ops.mesh.primitive_cylinder_add(vertices=sides, radius=radius, depth=length, location=mid)
    obj = bpy.context.active_object
    obj.name = name
    rot_quat = diff.to_track_quat('Z', 'Y')
    obj.rotation_euler = rot_quat.to_euler()
    for col in list(obj.users_collection):
        col.objects.unlink(obj)
    veh_col.objects.link(obj)
    obj.data.materials.append(mat)
    set_smooth_autosmooth(obj, 45.0)
    return obj


def add_box(name, center, size, mat, veh_col, rot=(0, 0, 0), bevel=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=center, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = size
    bpy.ops.object.transform_apply(scale=True)
    if bevel > 0:
        mod = obj.modifiers.new("Bevel", 'BEVEL')
        mod.width = bevel
        mod.segments = 2
        bpy.ops.object.modifier_apply(modifier=mod.name)
    for col in list(obj.users_collection):
        col.objects.unlink(obj)
    veh_col.objects.link(obj)
    obj.data.materials.append(mat)
    set_smooth_autosmooth(obj, 35.0)
    return obj


def build_ladder_rack(veh_col, mat_galv, mat_black_rubber):
    # Bed rails are at Z = 1.356 (1.349 + 0.007 ground shift), X = ±0.875, Y = -2.80 .. -0.84
    z_rail = 1.356
    z_top = 2.045
    x_bot = 0.875
    x_top = 0.760
    y_rear = -2.74
    y_mid = -0.90
    y_front = 0.60

    r_main = 0.024
    r_sub = 0.017

    for side, tag in [(-1, "L"), (1, "R")]:
        # Bolted bed rail base channel
        add_box(f"Rack_BaseRail_{tag}", (side * x_bot, -1.82, z_rail + 0.014),
                (0.065, 1.94, 0.028), mat_galv, veh_col, bevel=0.003)
        # Rear upright
        add_tube(f"Rack_PostRear_{tag}", (side * x_bot, y_rear, z_rail + 0.02),
                 (side * x_top, y_rear, z_top), r_main, mat_galv, veh_col)
        # Front bed upright (behind cab)
        add_tube(f"Rack_PostFront_{tag}", (side * x_bot, y_mid, z_rail + 0.02),
                 (side * x_top, y_mid, z_top), r_main, mat_galv, veh_col)
        # Top longitudinal side rail (extending over cab!)
        add_tube(f"Rack_TopRail_{tag}", (side * x_top, y_rear - 0.06, z_top),
                 (side * x_top, y_front + 0.04, z_top), r_main, mat_galv, veh_col)
        # Diagonal brace on rear upright
        add_tube(f"Rack_BraceRear_{tag}", (side * (x_bot - 0.03), y_rear + 0.36, z_rail + 0.03),
                 (side * x_top, y_rear, z_top - 0.16), r_sub, mat_galv, veh_col)
        # Diagonal brace on front upright
        add_tube(f"Rack_BraceFront_{tag}", (side * (x_bot - 0.03), y_mid - 0.36, z_rail + 0.03),
                 (side * x_top, y_mid, z_top - 0.16), r_sub, mat_galv, veh_col)
        # Mid side tie-down rail
        add_tube(f"Rack_MidSideBar_{tag}", (side * (x_bot - 0.055), y_rear, z_rail + 0.34),
                 (side * (x_bot - 0.055), y_mid, z_rail + 0.34), r_sub, mat_galv, veh_col)
        # End caps on front cantilever tip
        add_box(f"Rack_Cap_{tag}", (side * x_top, y_front + 0.055, z_top),
                (0.052, 0.03, 0.052), mat_black_rubber, veh_col, bevel=0.005)

    # 3 Main transverse crossbars + vertical load stop pegs
    for i, yc in enumerate([y_rear, y_mid, y_front]):
        add_tube(f"Rack_Crossbar_{i}", (-x_top - 0.02, yc, z_top),
                 (x_top + 0.02, yc, z_top), r_main, mat_galv, veh_col)
        for sx in (-x_top, x_top):
            add_tube(f"Rack_StopPeg_{i}_{'L' if sx < 0 else 'R'}",
                     (sx, yc, z_top), (sx, yc, z_top + 0.115), 0.014, mat_galv, veh_col)

    # Headache rack rear-window protector bars behind cab (at y_mid)
    add_tube("Rack_Headache_Bot", (-x_bot + 0.04, y_mid, z_rail + 0.06),
             (x_bot - 0.04, y_mid, z_rail + 0.06), r_sub, mat_galv, veh_col)
    for k, hx in enumerate([-0.60, -0.36, -0.12, 0.12, 0.36, 0.60]):
        add_tube(f"Rack_Headache_Vert_{k}", (hx, y_mid, z_rail + 0.06),
                 (hx * 0.94, y_mid, z_top - 0.02), 0.011, mat_galv, veh_col)


def build_extension_ladder(veh_col, mat_alu, mat_rubber, mat_strap_yellow, mat_steel_buckle):
    # Resting squarely on rack crossbars (z_top = 2.045, crossbar radius = 0.024 -> top of crossbar = 2.069)
    z_base = 2.072
    cx = 0.16  # offset slightly right of center for natural utility look
    width = 0.45
    y0, y1 = -2.92, 0.86  # 3.78m long extension ladder

    # Lower (base) ladder section
    rail_h = 0.068
    rail_w = 0.026
    z1 = z_base + rail_h / 2.0
    for side, tag in [(-1, "L"), (1, "R")]:
        rx = cx + side * (width / 2.0)
        add_box(f"Ladder_BaseRail_{tag}", (rx, (y0 + y1) / 2.0, z1),
                (rail_w, y1 - y0, rail_h), mat_alu, veh_col, bevel=0.003)
        # Rubber feet at both ends
        add_box(f"Ladder_FootRear_{tag}", (rx, y0 - 0.015, z1),
                (rail_w + 0.010, 0.04, rail_h + 0.010), mat_rubber, veh_col, bevel=0.004)
        add_box(f"Ladder_FootFront_{tag}", (rx, y1 + 0.015, z1),
                (rail_w + 0.010, 0.04, rail_h + 0.010), mat_rubber, veh_col, bevel=0.004)

    # 13 rungs on base section
    n_rungs = 13
    for i in range(n_rungs):
        ry = y0 + 0.22 + i * ((y1 - y0 - 0.44) / (n_rungs - 1))
        add_tube(f"Ladder_BaseRung_{i}", (cx - width / 2.0, ry, z1),
                 (cx + width / 2.0, ry, z1), 0.014, mat_alu, veh_col, sides=12)

    # Upper (fly) ladder section nested cleanly on top
    z2 = z_base + rail_h + 0.004 + rail_h / 2.0
    fly_w = width - 0.055
    fy0, fy1 = y0 + 0.28, y1 - 0.12
    for side, tag in [(-1, "L"), (1, "R")]:
        rx = cx + side * (fly_w / 2.0)
        add_box(f"Ladder_FlyRail_{tag}", (rx, (fy0 + fy1) / 2.0, z2),
                (rail_w * 0.9, fy1 - fy0, rail_h * 0.9), mat_alu, veh_col, bevel=0.003)
        add_box(f"Ladder_FlyCapF_{tag}", (rx, fy1 + 0.01, z2),
                (rail_w + 0.006, 0.03, rail_h), mat_rubber, veh_col, bevel=0.003)

    n_fly = 11
    for i in range(n_fly):
        ry = fy0 + 0.20 + i * ((fy1 - fy0 - 0.40) / (n_fly - 1))
        add_tube(f"Ladder_FlyRung_{i}", (cx - fly_w / 2.0, ry, z2),
                 (cx + fly_w / 2.0, ry, z2), 0.013, mat_alu, veh_col, sides=12)

    # Two bright yellow ratchet tie-down straps wrapping ladder to front & rear rack crossbars
    for idx, ys in enumerate([-2.74, -0.90, 0.60]):
        # Top strap segment across both ladder rails
        z_strap_top = z_base + 2 * rail_h + 0.010
        add_box(f"Strap_Top_{idx}", (cx, ys, z_strap_top),
                (width + 0.05, 0.042, 0.008), mat_strap_yellow, veh_col, bevel=0.001)
        # Left & right vertical strap drops down around crossbar
        for side, tag in [(-1, "L"), (1, "R")]:
            sx = cx + side * (width / 2.0 + 0.022)
            add_box(f"Strap_Drop_{idx}_{tag}", (sx, ys, (z_strap_top + 2.025) / 2.0),
                    (0.008, 0.042, z_strap_top - 2.025), mat_strap_yellow, veh_col, bevel=0.001)
        # Metallic ratchet buckle on the outer right side
        add_box(f"Strap_Buckle_{idx}", (cx + width / 2.0 + 0.032, ys, z_base + 0.06),
                (0.025, 0.065, 0.045), mat_steel_buckle, veh_col, bevel=0.003)


def build_bed_equipment(veh_col, mat_toolchest, mat_chrome, mat_rubber):
    # Bed floor after ground shift (+0.007) is at Z = 0.866
    z_bed = 0.866

    # 1. Dark Steel Crossover Tool Chest at front of bed (Y = -1.36 .. -0.88)
    chest_y = -1.12
    chest_h = 0.49
    add_box("Bed_ToolChest_Body", (0.0, chest_y, z_bed + chest_h / 2.0),
            (1.56, 0.48, chest_h), mat_toolchest, veh_col, bevel=0.012)
    # Slightly wider beveled lid resting cleanly on top
    add_box("Bed_ToolChest_Lid", (0.0, chest_y, z_bed + chest_h + 0.022),
            (1.60, 0.51, 0.048), mat_toolchest, veh_col, bevel=0.010)
    # Recessed chrome paddle latches on both sides
    for side, tag in [(-1, "L"), (1, "R")]:
        add_box(f"Bed_ToolChest_Latch_{tag}", (side * 0.79, chest_y, z_bed + chest_h - 0.05),
                (0.02, 0.14, 0.08), mat_chrome, veh_col, bevel=0.003)

    # 2. Three Bright Orange Reflective Safety Traffic Cones
    mat_orange = make_bsdf_mat("Cone_Safety_Orange", (0.98, 0.14, 0.005, 1.0),
                               metallic=0.0, roughness=0.32, clearcoat=0.25)
    mat_refl = make_bsdf_mat("Cone_Reflective_White", (0.95, 0.96, 0.98, 1.0),
                             metallic=0.10, roughness=0.14, clearcoat=0.85, specular=0.9)

    def make_traffic_cone(name, x, y, z, rot_z=0.0, height=0.75):
        # Heavy square black rubber base
        base_h = 0.042
        add_box(f"{name}_Base", (x, y, z + base_h / 2.0),
                (0.35, 0.35, base_h), mat_rubber, veh_col, rot=(0, 0, rot_z), bevel=0.010)
        # Main tapered orange cone body
        r_bot, r_top = 0.135, 0.032
        cone_h = height - base_h
        bpy.ops.mesh.primitive_cone_add(vertices=28, radius1=r_bot, radius2=r_top, depth=cone_h,
                                        location=(x, y, z + base_h + cone_h / 2.0))
        cone = bpy.context.active_object
        cone.name = f"{name}_Body"
        for col in list(cone.users_collection):
            col.objects.unlink(cone)
        veh_col.objects.link(cone)
        cone.data.materials.append(mat_orange)
        set_smooth_autosmooth(cone, 60.0)

        # Two crisp white reflective collar sleeves (positioned high so clearly visible over bed rails!)
        for bi, (f0, f1) in enumerate([(0.52, 0.66), (0.74, 0.86)]):
            r0 = r_bot + (r_top - r_bot) * f0 + 0.0025
            r1 = r_bot + (r_top - r_bot) * f1 + 0.0025
            bh = cone_h * (f1 - f0)
            bz = z + base_h + cone_h * ((f0 + f1) / 2.0)
            bpy.ops.mesh.primitive_cone_add(vertices=28, radius1=r0, radius2=r1, depth=bh, location=(x, y, bz))
            band = bpy.context.active_object
            band.name = f"{name}_Band_{bi}"
            for col in list(band.users_collection):
                col.objects.unlink(band)
            veh_col.objects.link(band)
            band.data.materials.append(mat_refl)
            set_smooth_autosmooth(band, 60.0)

    # Place 3 cones cleanly in the open bed space (avoiding wheel wells at |X|>0.64)
    make_traffic_cone("SafetyCone_1", -0.34, -1.78, z_bed, rot_z=0.18, height=0.76)
    make_traffic_cone("SafetyCone_2", 0.24, -2.02, z_bed, rot_z=-0.35, height=0.76)
    make_traffic_cone("SafetyCone_3", -0.18, -2.40, z_bed, rot_z=0.52, height=0.76)

    # 3. Bonus authentic ZESA touch: Coiled insulated heavy-duty power cable sitting next to cones
    bpy.ops.mesh.primitive_torus_add(major_radius=0.22, minor_radius=0.042, major_segments=32, minor_segments=14,
                                     location=(0.30, -2.45, z_bed + 0.042))
    coil = bpy.context.active_object
    coil.name = "Bed_PowerCable_Coil"
    for col in list(coil.users_collection):
        col.objects.unlink(coil)
    veh_col.objects.link(coil)
    coil.data.materials.append(mat_rubber)
    set_smooth_autosmooth(coil, 60.0)


def build_roof_amber_beacon(veh_col, mat_black_metal, mat_rubber):
    # Roof center is at X=0, Y=+0.18, Z=1.860 (after +0.007 ground shift)
    bx, by, bz = 0.0, 0.20, 1.856

    # Rubber mounting gasket
    bpy.ops.mesh.primitive_cylinder_add(vertices=28, radius=0.095, depth=0.012, location=(bx, by, bz + 0.006))
    gasket = bpy.context.active_object
    gasket.name = "Beacon_Gasket"
    for col in list(gasket.users_collection):
        col.objects.unlink(gasket)
    veh_col.objects.link(gasket)
    gasket.data.materials.append(mat_rubber)
    set_smooth_autosmooth(gasket, 45.0)

    # Black anodized aluminum base housing
    bpy.ops.mesh.primitive_cylinder_add(vertices=28, radius=0.088, depth=0.036, location=(bx, by, bz + 0.030))
    base = bpy.context.active_object
    base.name = "Beacon_Base"
    for col in list(base.users_collection):
        col.objects.unlink(base)
    veh_col.objects.link(base)
    base.data.materials.append(mat_black_metal)
    set_smooth_autosmooth(base, 45.0)

    # Internal glowing amber LED strobe core
    mat_led = make_bsdf_mat("Beacon_Amber_LED", (1.0, 0.45, 0.0, 1.0),
                            emission=(1.0, 0.48, 0.02, 1.0), emission_strength=14.0)
    bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=0.042, depth=0.075, location=(bx, by, bz + 0.088))
    core = bpy.context.active_object
    core.name = "Beacon_LED_Core"
    for col in list(core.users_collection):
        col.objects.unlink(core)
    veh_col.objects.link(core)
    core.data.materials.append(mat_led)
    set_smooth_autosmooth(core, 45.0)

    # Translucent amber polycarbonate dome
    mat_amber_dome = make_bsdf_mat("Beacon_Amber_Dome", (1.0, 0.42, 0.0, 1.0),
                                   metallic=0.0, roughness=0.07, clearcoat=1.0,
                                   specular=0.9, ior=1.54, transmission=0.72,
                                   emission=(1.0, 0.38, 0.0, 1.0), emission_strength=1.2)
    bpy.ops.mesh.primitive_cone_add(vertices=28, radius1=0.082, radius2=0.068, depth=0.105,
                                    location=(bx, by, bz + 0.100))
    dome = bpy.context.active_object
    dome.name = "Beacon_Amber_Dome"
    for col in list(dome.users_collection):
        col.objects.unlink(dome)
    veh_col.objects.link(dome)
    dome.data.materials.append(mat_amber_dome)
    set_smooth_autosmooth(dome, 60.0)

    # Rounded dome cap
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, radius=0.068,
                                         location=(bx, by, bz + 0.150))
    cap = bpy.context.active_object
    cap.name = "Beacon_Amber_Cap"
    cap.scale = (1.0, 1.0, 0.35)
    bpy.ops.object.transform_apply(scale=True)
    for col in list(cap.users_collection):
        col.objects.unlink(cap)
    veh_col.objects.link(cap)
    cap.data.materials.append(mat_amber_dome)
    set_smooth_autosmooth(cap, 60.0)


def export_vehicle_glb(veh_col):
    bpy.ops.object.select_all(action='DESELECT')
    for obj in veh_col.objects:
        obj.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=GLB_PATH,
        export_format='GLB',
        use_selection=True,
        export_apply=True,
        export_materials='EXPORT',
        export_texcoords=True,
        export_normals=True,
    )
    print(f"Exported GLB -> {GLB_PATH} ({os.path.getsize(GLB_PATH) / 1024:.1f} KB)")


def build_harare_asphalt_ground(env_col):
    # Realistic Harare sunlit asphalt road ground plane
    bpy.ops.mesh.primitive_plane_add(size=120.0, location=(0.0, 0.0, 0.0))
    ground = bpy.context.active_object
    ground.name = "Harare_Asphalt_Road"
    for col in list(ground.users_collection):
        col.objects.unlink(ground)
    env_col.objects.link(ground)

    mat = bpy.data.materials.new("Harare_Asphalt_Mat")
    mat.use_nodes = True
    nt = mat.node_tree
    nodes = nt.nodes
    links = nt.links
    bsdf = nodes.get("Principled BSDF")

    tc = nodes.new("ShaderNodeTexCoord")
    mapping = nodes.new("ShaderNodeMapping")
    links.new(tc.outputs["Object"], mapping.inputs["Vector"])

    # Fine tarmac aggregate noise
    n_fine = nodes.new("ShaderNodeTexNoise")
    n_fine.inputs["Scale"].default_value = 90.0
    n_fine.inputs["Detail"].default_value = 4.0
    n_fine.inputs["Roughness"].default_value = 0.72
    links.new(mapping.outputs["Vector"], n_fine.inputs["Vector"])

    # Macro wear / patch variation
    n_macro = nodes.new("ShaderNodeTexNoise")
    n_macro.inputs["Scale"].default_value = 0.65
    n_macro.inputs["Detail"].default_value = 3.0
    n_macro.inputs["Roughness"].default_value = 0.55
    links.new(mapping.outputs["Vector"], n_macro.inputs["Vector"])

    # Mix fine and macro for asphalt color (sun-baked warm dark grey tarmac)
    mix_f = nodes.new("ShaderNodeMix")
    mix_f.data_type = 'FLOAT'
    mix_f.inputs["Factor"].default_value = 0.45
    links.new(n_fine.outputs["Fac"], mix_f.inputs["A"])
    links.new(n_macro.outputs["Fac"], mix_f.inputs["B"])

    ramp_col = nodes.new("ShaderNodeValToRGB")
    ramp_col.color_ramp.elements[0].position = 0.25
    ramp_col.color_ramp.elements[0].color = (0.045, 0.046, 0.049, 1.0)
    ramp_col.color_ramp.elements[1].position = 0.78
    ramp_col.color_ramp.elements[1].color = (0.115, 0.114, 0.110, 1.0)
    links.new(mix_f.outputs["Result"], ramp_col.inputs["Fac"])

    # Roughness variation (matte asphalt 0.72 .. 0.92)
    ramp_r = nodes.new("ShaderNodeValToRGB")
    ramp_r.color_ramp.elements[0].position = 0.20
    ramp_r.color_ramp.elements[0].color = (0.70, 0.70, 0.70, 1.0)
    ramp_r.color_ramp.elements[1].position = 0.80
    ramp_r.color_ramp.elements[1].color = (0.92, 0.92, 0.92, 1.0)
    links.new(mix_f.outputs["Result"], ramp_r.inputs["Fac"])

    bump = nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.22
    bump.inputs["Distance"].default_value = 0.012
    links.new(n_fine.outputs["Fac"], bump.inputs["Height"])

    links.new(ramp_col.outputs["Color"], bsdf.inputs["Base Color"])
    links.new(ramp_r.outputs["Color"], bsdf.inputs["Roughness"])
    links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    bsdf.inputs["Specular"].default_value = 0.35
    ground.data.materials.append(mat)

    # Subtle weathered road edge line alongside the truck for scale & Harare street realism
    mat_line = make_bsdf_mat("Road_Yellow_Line", (0.78, 0.56, 0.06, 1.0), roughness=0.82)
    add_box("Harare_Road_EdgeLine", (-2.65, 0.0, 0.002), (0.14, 48.0, 0.004), mat_line, env_col)


def setup_world_and_camera(env_col):
    # Nishita Sky Texture (sun_elevation = 32 deg)
    world = bpy.data.worlds.new("Harare_Nishita_World")
    bpy.context.scene.world = world
    world.use_nodes = True
    nt = world.node_tree
    nodes = nt.nodes
    links = nt.links
    nodes.clear()

    out = nodes.new("ShaderNodeOutputWorld")
    bg = nodes.new("ShaderNodeBackground")
    sky = nodes.new("ShaderNodeTexSky")
    sky.sky_type = 'NISHITA'
    sky.sun_disc = True
    sky.sun_size = math.radians(0.65)
    sky.sun_intensity = 1.0
    sky.sun_elevation = math.radians(32.0)
    # Sun positioned front-right so the hero front-3/4 (+X, +Y) side is crisply lit with rich highlights
    sky.sun_rotation = math.radians(142.0)
    sky.altitude = 1490.0  # Harare elevation ~1,490m!
    sky.air_density = 1.0
    sky.dust_density = 1.15
    sky.ozone_density = 1.0

    bg.inputs["Strength"].default_value = 0.105  # Physically balanced for Filmic Medium High Contrast
    links.new(sky.outputs["Color"], bg.inputs["Color"])
    links.new(bg.outputs["Background"], out.inputs["Surface"])

    # Hero Front-3/4 Automotive Camera (+X, +Y looking at vehicle center)
    cam_data = bpy.data.cameras.new("Hero_Cam")
    cam_data.lens = 50.0
    cam_data.clip_start = 0.1
    cam_data.clip_end = 500.0
    cam_obj = bpy.data.objects.new("Hero_Cam", cam_data)
    env_col.objects.link(cam_obj)

    # Positioned cleanly at front-right 3/4 to showcase:
    # - White front Zimbabwe plate "AET 6024"
    # - Crisp "ZETDC / ZESA" door livery & blue/yellow side stripe
    # - Overhead galvanized ladder rack + aluminum extension ladder
    # - Roof amber hazard strobe beacon
    # - Orange reflective safety cones & tool chest peeking from the bed!
    cam_pos = mathutils.Vector((5.85, 6.05, 2.32))
    target = mathutils.Vector((-0.08, -0.12, 1.05))
    cam_obj.location = cam_pos
    direction = target - cam_pos
    cam_obj.rotation_euler = direction.to_track_quat('-Z', 'Y').to_euler()
    bpy.context.scene.camera = cam_obj


def configure_cycles_render():
    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    scene.cycles.device = 'CPU'
    scene.cycles.samples = 64
    try:
        scene.cycles.use_denoising = True
        scene.cycles.denoiser = 'OPENIMAGEDENOISE'
    except Exception as e:
        print(f"Denoiser OPENIMAGEDENOISE unavailable in this Blender build ({e}); using 64 samples without OIDN")
        scene.cycles.use_denoising = False
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.035
    scene.cycles.max_bounces = 4
    scene.cycles.diffuse_bounces = 2
    scene.cycles.glossy_bounces = 3
    scene.cycles.transmission_bounces = 3
    scene.cycles.transparent_max_bounces = 4

    scene.render.resolution_x = 1600
    scene.render.resolution_y = 900
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = 'PNG'
    scene.render.filepath = PREVIEW_PATH

    scene.view_settings.view_transform = 'Filmic'
    scene.view_settings.look = 'Medium High Contrast'
    scene.view_settings.exposure = -0.25
    scene.view_settings.gamma = 1.0


def main():
    clear_scene()
    veh_col = bpy.data.collections.new("ZESA_Utility_Pickup")
    env_col = bpy.data.collections.new("Render_Environment")
    bpy.context.scene.collection.children.link(veh_col)
    bpy.context.scene.collection.children.link(env_col)

    truck = import_and_upgrade_truck(veh_col)
    add_livery_decals(truck, veh_col)
    add_license_plates(veh_col)

    mat_galv = make_galvanized_steel_mat()
    mat_alu = make_bsdf_mat("Brushed_Aluminum", (0.76, 0.78, 0.80, 1.0), metallic=0.92, roughness=0.26)
    mat_rubber = make_bsdf_mat("Matte_Black_Rubber", (0.025, 0.025, 0.028, 1.0), metallic=0.0, roughness=0.84)
    mat_black_metal = make_bsdf_mat("Black_Anodized_Metal", (0.03, 0.032, 0.036, 1.0), metallic=0.75, roughness=0.35)
    mat_strap_yellow = make_bsdf_mat("Ratchet_Strap_Yellow", (0.95, 0.68, 0.02, 1.0), metallic=0.0, roughness=0.72)
    mat_chrome = make_bsdf_mat("Stainless_Chrome", (0.82, 0.84, 0.86, 1.0), metallic=0.96, roughness=0.14)
    mat_toolchest = make_toolchest_steel_mat()

    build_ladder_rack(veh_col, mat_galv, mat_rubber)
    build_extension_ladder(veh_col, mat_alu, mat_rubber, mat_strap_yellow, mat_chrome)
    build_bed_equipment(veh_col, mat_toolchest, mat_chrome, mat_rubber)
    build_roof_amber_beacon(veh_col, mat_black_metal, mat_rubber)

    # Export clean GLB before adding ground/camera
    export_vehicle_glb(veh_col)

    # Build Harare asphalt ground + Nishita sky + hero camera + Cycles render
    build_harare_asphalt_ground(env_col)
    setup_world_and_camera(env_col)
    configure_cycles_render()

    # Save blend file for easy tweaking if QA finds anything
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(TEX_DIR, "zesa_pickup_v3.blend"))

    print("Starting Cycles 1600x900 64-sample render...")
    bpy.ops.render.render(write_still=True)
    print(f"Render complete -> {PREVIEW_PATH}")


if __name__ == "__main__":
    main()
