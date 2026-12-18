import bpy
import bmesh
import math
import os
from mathutils import Vector, Euler

BASE_GLB = "/tmp/veh_v3/openx/extracted/vehicles/fiat_ducato_2014/fiat_ducato_2014.glb"
TEX_DIR = "/tmp/veh_v3/city_harare_van/textures"
OUT_GLB = "/working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d/output/batch3_cars_v3/veh08_city_harare_van.glb"
OUT_PNG = "/working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d/output/batch3_cars_v3/preview_veh08_city_harare_van_v3.png"

os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=BASE_GLB)

# Remove default VEVALABS license plates
for lp_name in ["License_Plate_0", "License_Plate_1"]:
    obj = bpy.data.objects.get(lp_name)
    if obj:
        bpy.data.objects.remove(obj, do_unlink=True)


def set_principled(mat, base_color, metallic=0.0, roughness=0.5, specular=0.5,
                   clearcoat=0.0, clearcoat_roughness=0.05, transmission=0.0, ior=1.45,
                   emission=None, emission_strength=0.0, bump_scale=0.0, bump_strength=0.0):
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (400, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (100, 0)
    bsdf.inputs["Base Color"].default_value = base_color
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Specular"].default_value = specular
    bsdf.inputs["Clearcoat"].default_value = clearcoat
    bsdf.inputs["Clearcoat Roughness"].default_value = clearcoat_roughness
    bsdf.inputs["Transmission"].default_value = transmission
    bsdf.inputs["IOR"].default_value = ior
    if emission is not None:
        bsdf.inputs["Emission"].default_value = emission
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    if bump_scale > 0.0 and bump_strength > 0.0:
        tex_coord = nt.nodes.new("ShaderNodeTexCoord")
        tex_coord.location = (-500, -200)
        noise = nt.nodes.new("ShaderNodeTexNoise")
        noise.location = (-300, -200)
        noise.inputs["Scale"].default_value = bump_scale
        noise.inputs["Detail"].default_value = 6.0
        bump = nt.nodes.new("ShaderNodeBump")
        bump.location = (-100, -200)
        bump.inputs["Strength"].default_value = bump_strength
        bump.inputs["Distance"].default_value = 0.002
        nt.links.new(tex_coord.outputs["Object"], noise.inputs["Vector"])
        nt.links.new(noise.outputs["Fac"], bump.inputs["Height"])
        nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])


# 1. Separate clear headlight/taillight glass from tinted cabin windows
clear_glass_mat = bpy.data.materials.new("Headlight_Clear_Glass")
set_principled(clear_glass_mat, (0.95, 0.97, 1.0, 1.0), metallic=0.0, roughness=0.03,
               specular=0.8, clearcoat=1.0, clearcoat_roughness=0.02, transmission=0.92, ior=1.50)

for obj_name in ["Frontlights", "Backlights", "Mirror_Side_Left_0", "Mirror_Side_Right_0"]:
    obj = bpy.data.objects.get(obj_name)
    if obj:
        for slot in obj.material_slots:
            if slot.material and slot.material.name == "Body_Glass":
                slot.material = clear_glass_mat

# 2. Upgrade vehicle PBR materials
if "Body" in bpy.data.materials:
    set_principled(bpy.data.materials["Body"], (0.88, 0.89, 0.90, 1.0),
                   metallic=0.02, roughness=0.15, specular=0.58,
                   clearcoat=1.0, clearcoat_roughness=0.035)

if "Black_Plastic" in bpy.data.materials:
    set_principled(bpy.data.materials["Black_Plastic"], (0.025, 0.026, 0.029, 1.0),
                   metallic=0.0, roughness=0.58, specular=0.42,
                   bump_scale=450.0, bump_strength=0.025)

if "Tire" in bpy.data.materials:
    set_principled(bpy.data.materials["Tire"], (0.017, 0.018, 0.020, 1.0),
                   metallic=0.0, roughness=0.78, specular=0.28,
                   bump_scale=300.0, bump_strength=0.035)

if "Metal" in bpy.data.materials:
    set_principled(bpy.data.materials["Metal"], (0.60, 0.62, 0.65, 1.0),
                   metallic=0.85, roughness=0.28, specular=0.6, clearcoat=0.25)

if "Metal_Dark" in bpy.data.materials:
    set_principled(bpy.data.materials["Metal_Dark"], (0.12, 0.13, 0.14, 1.0),
                   metallic=0.82, roughness=0.38, specular=0.5)

if "Chrome" in bpy.data.materials:
    set_principled(bpy.data.materials["Chrome"], (0.92, 0.93, 0.95, 1.0),
                   metallic=0.98, roughness=0.06, specular=0.9)

if "Body_Glass" in bpy.data.materials:
    # Dark tinted automotive front/side windows with crisp sky reflections
    set_principled(bpy.data.materials["Body_Glass"], (0.010, 0.016, 0.018, 1.0),
                   metallic=0.05, roughness=0.02, specular=0.95,
                   clearcoat=1.0, clearcoat_roughness=0.015, transmission=0.16, ior=1.52)

if "Mirror_Glass" in bpy.data.materials:
    set_principled(bpy.data.materials["Mirror_Glass"], (0.90, 0.92, 0.94, 1.0),
                   metallic=1.0, roughness=0.02, specular=1.0)

if "Lens_Red" in bpy.data.materials:
    set_principled(bpy.data.materials["Lens_Red"], (0.55, 0.02, 0.02, 1.0),
                   metallic=0.0, roughness=0.06, specular=0.8, clearcoat=1.0, transmission=0.55, ior=1.49)

if "Lamp_White" in bpy.data.materials:
    set_principled(bpy.data.materials["Lamp_White"], (0.95, 0.96, 0.98, 1.0),
                   metallic=0.2, roughness=0.12, emission=(1.0, 0.97, 0.90, 1.0), emission_strength=0.6)

if "Lamp_Amber" in bpy.data.materials:
    set_principled(bpy.data.materials["Lamp_Amber"], (0.90, 0.35, 0.02, 1.0),
                   metallic=0.1, roughness=0.12, clearcoat=0.8)


# 3. Helper for UV-mapped decal materials
def make_decal_material(name, img_path, has_alpha=True, roughness=0.20, clearcoat=0.85):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    if has_alpha:
        mat.blend_method = 'BLEND'
        mat.shadow_method = 'NONE'
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (400, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (100, 0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Specular"].default_value = 0.55
    bsdf.inputs["Clearcoat"].default_value = clearcoat
    bsdf.inputs["Clearcoat Roughness"].default_value = 0.04
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.location = (-250, 0)
    img = bpy.data.images.load(img_path)
    img.pack()
    tex.image = img
    tex.extension = 'CLIP'
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    if has_alpha:
        nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


# 4. Surface-conformed decal builder via scene ray_cast
bpy.context.view_layer.update()
depsgraph = bpy.context.evaluated_depsgraph_get()
scene = bpy.context.scene


def create_conformed_decal(name, img_path, mode, x_range, y_range, z_range, nu=36, nv=14,
                           offset=0.004, flip_u=False, flip_v=False, allowed_objs=None):
    """
    Create a subdivided quad mesh conformed precisely to the van surface via ray_cast.
    mode: 'RIGHT' (ray +Y from Y=-2.5), 'LEFT' (ray -Y from Y=+2.5),
          'HOOD' (ray -Z from Z=2.5), 'REAR' (ray +X from X=-3.2)
    """
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    scene.collection.objects.link(obj)

    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    grid = []
    for iv in range(nv + 1):
        v_frac = iv / nv
        row = []
        for iu in range(nu + 1):
            u_frac = iu / nu
            if mode == 'RIGHT':
                x = x_range[0] + u_frac * (x_range[1] - x_range[0])
                z = z_range[0] + v_frac * (z_range[1] - z_range[0])
                origin = Vector((x, -2.5, z))
                direction = Vector((0, 1, 0))
                fallback = Vector((x, -1.01, z))
                out_dir = Vector((0, -1, 0))
            elif mode == 'LEFT':
                x = x_range[0] + u_frac * (x_range[1] - x_range[0])
                z = z_range[0] + v_frac * (z_range[1] - z_range[0])
                origin = Vector((x, 2.5, z))
                direction = Vector((0, -1, 0))
                fallback = Vector((x, 1.01, z))
                out_dir = Vector((0, 1, 0))
            elif mode == 'HOOD':
                # u runs along Y (-Y to +Y), v runs along X (front=low v to rear=high v)
                y = y_range[0] + u_frac * (y_range[1] - y_range[0])
                x = x_range[1] - v_frac * (x_range[1] - x_range[0])
                origin = Vector((x, y, 2.5))
                direction = Vector((0, 0, -1))
                fallback = Vector((x, y, 1.25))
                out_dir = Vector((0.5, 0, 0.86))
            elif mode == 'REAR':
                y = y_range[0] + u_frac * (y_range[1] - y_range[0])
                z = z_range[0] + v_frac * (z_range[1] - z_range[0])
                origin = Vector((-3.2, y, z))
                direction = Vector((1, 0, 0))
                fallback = Vector((-2.39, y, z))
                out_dir = Vector((-1, 0, 0))

            hit, loc, norm, idx, hit_obj, _ = scene.ray_cast(depsgraph, origin, direction)
            if hit and (allowed_objs is None or hit_obj.name in allowed_objs):
                pos = loc + norm.normalized() * offset
            else:
                pos = fallback + out_dir.normalized() * offset
            vert = bm.verts.new(pos)
            row.append((vert, u_frac, v_frac))
        grid.append(row)

    for iv in range(nv):
        for iu in range(nu):
            v00, u00, w00 = grid[iv][iu]
            v10, u10, w10 = grid[iv][iu + 1]
            v11, u11, w11 = grid[iv + 1][iu + 1]
            v01, u01, w01 = grid[iv + 1][iu]
            if mode in ('RIGHT', 'HOOD'):
                verts = [v00, v10, v11, v01]
                uvs = [(u00, w00), (u10, w10), (u11, w11), (u01, w01)]
            else:
                verts = [v00, v01, v11, v10]
                uvs = [(u00, w00), (u01, w01), (u11, w11), (u10, w10)]
            f = bm.faces.new(verts)
            for loop, (uu, vv) in zip(f.loops, uvs):
                if flip_u:
                    uu = 1.0 - uu
                if flip_v:
                    vv = 1.0 - vv
                loop[uv_layer].uv = (uu, vv)

    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()

    # Smooth shading
    for p in mesh.polygons:
        p.use_smooth = True

    mat = make_decal_material(name + "_Mat", img_path, has_alpha=True)
    obj.data.materials.append(mat)
    # Prevent floating decal from casting faint shadow onto white paint
    obj.visible_shadow = False
    return obj


# Place side panel decals (both sides), lower stripes (both sides), hood decal, rear decal
side_objs = {"Exterior_Static", "Door_Right_0", "Door_Right_1", "Door_Left_0", "Door_Left_1"}

# Right side upper cargo panel (Hero side, facing -Y)
create_conformed_decal(
    "Decal_Side_Right_Main",
    os.path.join(TEX_DIR, "livery_side_panel.png"),
    mode='RIGHT',
    x_range=(-2.05, 0.15), y_range=(0, 0), z_range=(1.40, 2.08),
    nu=36, nv=14, offset=0.004, flip_u=False, allowed_objs=side_objs
)

# Left side upper cargo panel (facing +Y, flip_u so text reads left-to-right from outside)
create_conformed_decal(
    "Decal_Side_Left_Main",
    os.path.join(TEX_DIR, "livery_side_panel.png"),
    mode='LEFT',
    x_range=(-2.05, 0.15), y_range=(0, 0), z_range=(1.40, 2.08),
    nu=36, nv=14, offset=0.004, flip_u=True, allowed_objs=side_objs
)

# Right side lower municipal stripe (cleanly below handles, above black rub strip)
create_conformed_decal(
    "Decal_Side_Right_Stripe",
    os.path.join(TEX_DIR, "livery_side_stripe.png"),
    mode='RIGHT',
    x_range=(-2.18, 1.15), y_range=(0, 0), z_range=(0.86, 1.04),
    nu=44, nv=6, offset=0.004, flip_u=False, allowed_objs=side_objs
)

# Left side lower municipal stripe
create_conformed_decal(
    "Decal_Side_Left_Stripe",
    os.path.join(TEX_DIR, "livery_side_stripe.png"),
    mode='LEFT',
    x_range=(-2.18, 1.15), y_range=(0, 0), z_range=(0.86, 1.04),
    nu=44, nv=6, offset=0.004, flip_u=False, allowed_objs=side_objs
)

# Hood livery decal (on Door_Front_0)
create_conformed_decal(
    "Decal_Hood_Harare",
    os.path.join(TEX_DIR, "livery_hood.png"),
    mode='HOOD',
    x_range=(1.86, 2.25), y_range=(-0.48, 0.48), z_range=(0, 0),
    nu=28, nv=16, offset=0.004, flip_u=False, allowed_objs={"Door_Front_0"}
)

# Rear door livery decal
create_conformed_decal(
    "Decal_Rear_Harare",
    os.path.join(TEX_DIR, "livery_rear.png"),
    mode='REAR',
    x_range=(0, 0), y_range=(-0.72, 0.72), z_range=(1.45, 1.99),
    nu=24, nv=12, offset=0.005, flip_u=True, allowed_objs={"Door_Rear_0", "Door_Rear_1"}
)


# 5. Authentic Zimbabwe License Plates ("AEM 1185", white front, yellow rear)
def create_license_plate(name, img_path, center, size_w, size_h, facing='+X'):
    """Create beveled black plate holder + UV-mapped Zimbabwe aluminum plate."""
    # Backing frame
    bm_frame = bmesh.new()
    bmesh.ops.create_cube(bm_frame, size=1.0)
    bmesh.ops.scale(bm_frame, vec=(0.010, size_w + 0.014, size_h + 0.014), verts=bm_frame.verts)
    mesh_f = bpy.data.meshes.new(name + "_FrameMesh")
    bm_frame.to_mesh(mesh_f)
    bm_frame.free()
    obj_f = bpy.data.objects.new(name + "_Frame", mesh_f)
    scene.collection.objects.link(obj_f)
    obj_f.location = center
    if "Black_Plastic" in bpy.data.materials:
        obj_f.data.materials.append(bpy.data.materials["Black_Plastic"])

    # Plate face quad
    mesh_p = bpy.data.meshes.new(name + "_Mesh")
    obj_p = bpy.data.objects.new(name, mesh_p)
    scene.collection.objects.link(obj_p)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    hw = size_w / 2.0
    hh = size_h / 2.0
    if facing == '+X':
        x_off = 0.006
        v0 = bm.verts.new((x_off, -hw, -hh))
        v1 = bm.verts.new((x_off,  hw, -hh))
        v2 = bm.verts.new((x_off,  hw,  hh))
        v3 = bm.verts.new((x_off, -hw,  hh))
        f = bm.faces.new([v0, v1, v2, v3])
        uvs = [(0, 0), (1, 0), (1, 1), (0, 1)]
    else:  # '-X'
        x_off = -0.006
        v0 = bm.verts.new((x_off,  hw, -hh))
        v1 = bm.verts.new((x_off, -hw, -hh))
        v2 = bm.verts.new((x_off, -hw,  hh))
        v3 = bm.verts.new((x_off,  hw,  hh))
        f = bm.faces.new([v0, v1, v2, v3])
        uvs = [(0, 0), (1, 0), (1, 1), (0, 1)]
    for loop, uv in zip(f.loops, uvs):
        loop[uv_layer].uv = uv
    bm.normal_update()
    bm.to_mesh(mesh_p)
    bm.free()

    obj_p.location = center
    mat = make_decal_material(name + "_Mat", img_path, has_alpha=False, roughness=0.25, clearcoat=0.6)
    obj_p.data.materials.append(mat)
    return obj_f, obj_p


# Front plate: exact License_Plate_0 coordinates X=2.497, Y=0.0, Z=0.500
create_license_plate(
    "Zim_Plate_Front",
    os.path.join(TEX_DIR, "plate_front_zim.png"),
    center=Vector((2.497, 0.0, 0.500)),
    size_w=0.522, size_h=0.106, facing='+X'
)

# Rear plate: exact License_Plate_1 coordinates X=-2.385, Y=0.422, Z=0.877
create_license_plate(
    "Zim_Plate_Rear",
    os.path.join(TEX_DIR, "plate_rear_zim.png"),
    center=Vector((-2.385, 0.422, 0.877)),
    size_w=0.524, size_h=0.106, facing='-X'
)


# 6. Roof-Mounted Galvanized Utility Rack + Amber Municipal Work Beacon
galv_mat = bpy.data.materials.new("Galvanized_Steel")
galv_mat.use_nodes = True
nt = galv_mat.node_tree
nt.nodes.clear()
g_out = nt.nodes.new("ShaderNodeOutputMaterial")
g_bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
g_bsdf.inputs["Base Color"].default_value = (0.64, 0.66, 0.69, 1.0)
g_bsdf.inputs["Metallic"].default_value = 0.88
g_bsdf.inputs["Specular"].default_value = 0.6
g_tc = nt.nodes.new("ShaderNodeTexCoord")
g_vor = nt.nodes.new("ShaderNodeTexVoronoi")
g_vor.inputs["Scale"].default_value = 45.0
g_ramp = nt.nodes.new("ShaderNodeValToRGB")
g_ramp.color_ramp.elements[0].position = 0.1
g_ramp.color_ramp.elements[0].color = (0.26, 0.26, 0.26, 1.0)
g_ramp.color_ramp.elements[1].position = 0.9
g_ramp.color_ramp.elements[1].color = (0.44, 0.44, 0.44, 1.0)
nt.links.new(g_tc.outputs["Object"], g_vor.inputs["Vector"])
nt.links.new(g_vor.outputs["Distance"], g_ramp.inputs["Fac"])
nt.links.new(g_ramp.outputs["Color"], g_bsdf.inputs["Roughness"])
nt.links.new(g_bsdf.outputs["BSDF"], g_out.inputs["Surface"])

rack_black_mat = bpy.data.materials["Black_Plastic"]


def add_box(name, loc, scale, mat, rot=(0, 0, 0)):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=scale, verts=bm.verts)
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=min(scale)*0.12, segments=2, affect='EDGES')
    mesh = bpy.data.meshes.new(name + "_M")
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons:
        p.use_smooth = True
    obj = bpy.data.objects.new(name, mesh)
    scene.collection.objects.link(obj)
    obj.location = loc
    obj.rotation_euler = rot
    obj.data.materials.append(mat)
    return obj


def add_cyl(name, loc, radius, depth, mat, rot=(0, 0, 0), segs=24):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=radius, radius2=radius, depth=depth)
    mesh = bpy.data.meshes.new(name + "_M")
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons:
        p.use_smooth = True
    obj = bpy.data.objects.new(name, mesh)
    scene.collection.objects.link(obj)
    obj.location = loc
    obj.rotation_euler = rot
    obj.data.materials.append(mat)
    return obj


# Roof rack geometry (X from -2.14 to +0.62, Y from -0.74 to +0.74, base rails at Z=2.32, guard rails at Z=2.42)
rack_y = 0.73
z_base = 2.325
z_top  = 2.425

# 6 heavy-duty roof mounting feet resting directly on roof surface (~Z=2.20)
for fx in [-1.92, -0.68, 0.48]:
    for sy in [-1, 1]:
        # Probe exact roof Z at (fx, sy * rack_y)
        hit, loc, _, _, _, _ = scene.ray_cast(depsgraph, Vector((fx, sy * rack_y, 3.0)), Vector((0, 0, -1)))
        rz = loc.z if hit else 2.20
        foot_h = (z_base - rz) + 0.015
        add_box(f"Rack_Foot_{fx:.1f}_{sy}", (fx, sy * rack_y, rz + foot_h/2 - 0.01), (0.09, 0.045, foot_h), rack_black_mat)
        # Base pad on roof
        add_box(f"Rack_Pad_{fx:.1f}_{sy}", (fx, sy * rack_y, rz + 0.008), (0.12, 0.065, 0.016), rack_black_mat)

# Lower longitudinal side beams (galvanized square tubing)
for sy in [-1, 1]:
    add_box(f"Rack_LowerRail_{sy}", (-0.76, sy * rack_y, z_base), (2.82, 0.036, 0.036), galv_mat)
    # Upper perimeter guard rails
    add_box(f"Rack_UpperRail_{sy}", (-0.76, sy * rack_y, z_top), (2.78, 0.026, 0.026), galv_mat)
    # Vertical stanchion posts connecting lower & upper rails
    for px in [-2.12, -1.44, -0.76, -0.08, 0.60]:
        add_box(f"Rack_Post_{px:.1f}_{sy}", (px, sy * rack_y, (z_base + z_top)/2), (0.026, 0.026, z_top - z_base), galv_mat)

# 6 Transverse crossbars
for cx in [-2.08, -1.54, -1.00, -0.46, 0.08, 0.60]:
    add_box(f"Rack_Crossbar_{cx:.2f}", (cx, 0.0, z_base), (0.038, rack_y * 2.0, 0.030), galv_mat)

# Rear ladder roller bar (cylindrical galvanized roller)
add_cyl("Rack_Rear_Roller", (-2.18, 0.0, z_top - 0.02), radius=0.024, depth=rack_y * 1.94, mat=galv_mat, rot=(math.radians(90), 0, 0))
for sy in [-1, 1]:
    add_box(f"Rack_RollerArm_{sy}", (-2.16, sy * rack_y, z_top - 0.03), (0.08, 0.022, 0.08), galv_mat)

# Front aerodynamic wind deflector fairing
add_box("Rack_WindFairing", (0.67, 0.0, z_base - 0.025), (0.014, rack_y * 1.92, 0.11), rack_black_mat, rot=(0, math.radians(-32), 0))

# Amber Municipal Work Beacon Light mounted on front-center crossbar (X=0.60, Y=0.0)
bx, by, bz = 0.60, 0.0, z_base + 0.015
# Mounting plate
add_box("Beacon_MountPlate", (bx, by, bz + 0.008), (0.19, 0.21, 0.016), rack_black_mat)
# Weatherproof black cylindrical base
add_cyl("Beacon_Base", (bx, by, bz + 0.042), radius=0.088, depth=0.056, mat=rack_black_mat, segs=32)

# Internal glowing amber LED core
beacon_emit_mat = bpy.data.materials.new("Beacon_Amber_Core")
set_principled(beacon_emit_mat, (1.0, 0.45, 0.02, 1.0), metallic=0.1, roughness=0.2,
               emission=(1.0, 0.46, 0.02, 1.0), emission_strength=10.0)
add_cyl("Beacon_LED_Core", (bx, by, bz + 0.115), radius=0.042, depth=0.095, mat=beacon_emit_mat, segs=24)

# Outer translucent amber polycarbonate dome (beveled cylinder + rounded top)
beacon_dome_mat = bpy.data.materials.new("Beacon_Amber_Dome")
set_principled(beacon_dome_mat, (1.0, 0.48, 0.03, 1.0), metallic=0.0, roughness=0.07,
               specular=0.9, clearcoat=1.0, clearcoat_roughness=0.02, transmission=0.80, ior=1.54,
               emission=(1.0, 0.42, 0.02, 1.0), emission_strength=0.45)

bm_d = bmesh.new()
bmesh.ops.create_cone(bm_d, cap_ends=True, cap_tris=False, segments=36, radius1=0.082, radius2=0.072, depth=0.125)
top_edges = [e for e in bm_d.edges if all(v.co.z > 0.05 for v in e.verts)]
bmesh.ops.bevel(bm_d, geom=top_edges, offset=0.025, segments=5, affect='EDGES')
mesh_d = bpy.data.meshes.new("Beacon_Dome_M")
bm_d.to_mesh(mesh_d)
bm_d.free()
for p in mesh_d.polygons:
    p.use_smooth = True
obj_d = bpy.data.objects.new("Beacon_Amber_Dome", mesh_d)
scene.collection.objects.link(obj_d)
obj_d.location = (bx, by, bz + 0.128)
obj_d.data.materials.append(beacon_dome_mat)


# 7. Ground all vehicle meshes cleanly at Z = 0.000
bpy.context.view_layer.update()
vehicle_objs = [o for o in bpy.data.objects if o.type == 'MESH']
min_z = 1e9
for o in vehicle_objs:
    for corner in o.bound_box:
        wc = o.matrix_world @ Vector(corner)
        if wc.z < min_z:
            min_z = wc.z
print(f"Vehicle min Z before grounding: {min_z:.5f}")
if abs(min_z) > 1e-4:
    # Shift top-level objects
    for o in bpy.data.objects:
        if o.parent is None:
            o.location.z -= min_z
    bpy.context.view_layer.update()

# Verify final Z grounding
min_z_final = min((o.matrix_world @ Vector(c)).z for o in vehicle_objs for c in o.bound_box)
max_z_final = max((o.matrix_world @ Vector(c)).z for o in vehicle_objs for c in o.bound_box)
print(f"Vehicle final Z range: [{min_z_final:.5f}, {max_z_final:.4f}]")


# 8. Export clean vehicle-only GLB (BEFORE adding ground plane, camera, or lights)
bpy.ops.file.pack_all()
bpy.ops.export_scene.gltf(
    filepath=OUT_GLB,
    export_format='GLB',
    export_apply=True,
    export_texcoords=True,
    export_normals=True,
    export_materials='EXPORT'
)
print(f"Exported GLB to {OUT_GLB} ({os.path.getsize(OUT_GLB)/1024:.1f} KB)")


# 9. Build Photorealistic Harare Asphalt Road Environment for Hero Cycles Render
bpy.ops.mesh.primitive_plane_add(size=80.0, location=(0.0, 0.0, 0.0))
road = bpy.context.active_object
road.name = "Harare_Asphalt_Road"

road_mat = bpy.data.materials.new("Harare_Asphalt")
road_mat.use_nodes = True
nt = road_mat.node_tree
nt.nodes.clear()
r_out = nt.nodes.new("ShaderNodeOutputMaterial")
r_bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
r_bsdf.inputs["Specular"].default_value = 0.35

tc = nt.nodes.new("ShaderNodeTexCoord")
# Fine asphalt aggregate grain
n_fine = nt.nodes.new("ShaderNodeTexNoise")
n_fine.inputs["Scale"].default_value = 280.0
n_fine.inputs["Detail"].default_value = 10.0
n_fine.inputs["Roughness"].default_value = 0.7

# Medium weathered patches / tire tracks & subtle Harare red-ochre road dust
n_med = nt.nodes.new("ShaderNodeTexNoise")
n_med.inputs["Scale"].default_value = 4.5
n_med.inputs["Detail"].default_value = 6.0

ramp_col = nt.nodes.new("ShaderNodeValToRGB")
ramp_col.color_ramp.elements[0].position = 0.25
ramp_col.color_ramp.elements[0].color = (0.042, 0.043, 0.046, 1.0)
ramp_col.color_ramp.elements[1].position = 0.78
ramp_col.color_ramp.elements[1].color = (0.095, 0.090, 0.084, 1.0)  # subtle warm dusty asphalt

ramp_rough = nt.nodes.new("ShaderNodeValToRGB")
ramp_rough.color_ramp.elements[0].position = 0.2
ramp_rough.color_ramp.elements[0].color = (0.62, 0.62, 0.62, 1.0)
ramp_rough.color_ramp.elements[1].position = 0.8
ramp_rough.color_ramp.elements[1].color = (0.86, 0.86, 0.86, 1.0)

bump_r = nt.nodes.new("ShaderNodeBump")
bump_r.inputs["Strength"].default_value = 0.16
bump_r.inputs["Distance"].default_value = 0.008

nt.links.new(tc.outputs["Object"], n_fine.inputs["Vector"])
nt.links.new(tc.outputs["Object"], n_med.inputs["Vector"])
nt.links.new(n_med.outputs["Fac"], ramp_col.inputs["Fac"])
nt.links.new(n_med.outputs["Fac"], ramp_rough.inputs["Fac"])
nt.links.new(n_fine.outputs["Fac"], bump_r.inputs["Height"])
nt.links.new(ramp_col.outputs["Color"], r_bsdf.inputs["Base Color"])
nt.links.new(ramp_rough.outputs["Color"], r_bsdf.inputs["Roughness"])
nt.links.new(bump_r.outputs["Normal"], r_bsdf.inputs["Normal"])
nt.links.new(r_bsdf.outputs["BSDF"], r_out.inputs["Surface"])
road.data.materials.append(road_mat)

# Subtle painted white road edge line for Harare street realism
bpy.ops.mesh.primitive_plane_add(size=1.0, location=(0.0, -2.35, 0.002))
line_obj = bpy.context.active_object
line_obj.scale = (45.0, 0.12, 1.0)
line_mat = bpy.data.materials.new("Road_Line_White")
set_principled(line_mat, (0.65, 0.64, 0.60, 1.0), roughness=0.82, bump_scale=200.0, bump_strength=0.1)
line_obj.data.materials.append(line_mat)


# 10. Nishita Sky Lighting (sun_elevation=32 deg) & Filmic Medium High Contrast
world = bpy.data.worlds.new("Harare_Sky")
scene.world = world
world.use_nodes = True
wnt = world.node_tree
wnt.nodes.clear()
w_out = wnt.nodes.new("ShaderNodeOutputWorld")
w_bg = wnt.nodes.new("ShaderNodeBackground")
w_bg.inputs["Strength"].default_value = 0.85
sky = wnt.nodes.new("ShaderNodeTexSky")
sky.sky_type = 'NISHITA'
sky.sun_disc = True
sky.sun_size = math.radians(0.65)
sky.sun_intensity = 1.0
sky.sun_elevation = math.radians(32.0)
sky.sun_rotation = math.radians(-38.0)  # Warm front-right Harare afternoon sun
sky.altitude = 1483.0  # Harare's actual elevation (1,483 m!)
sky.air_density = 1.0
sky.dust_density = 1.15
sky.ozone_density = 1.0
wnt.links.new(sky.outputs["Color"], w_bg.inputs["Color"])
wnt.links.new(w_bg.outputs["Background"], w_out.inputs["Surface"])

scene.view_settings.view_transform = 'Filmic'
scene.view_settings.look = 'Medium High Contrast'
scene.view_settings.exposure = -0.35

# 11. Hero Front-3/4 Camera (1600x900)
cam_data = bpy.data.cameras.new("Hero_Camera")
cam_data.lens = 50.0
cam_data.sensor_width = 36.0
cam_obj = bpy.data.objects.new("Hero_Camera", cam_data)
scene.collection.objects.link(cam_obj)
scene.camera = cam_obj

# Position camera at classic automotive hero front-3/4 angle
cam_obj.location = Vector((5.55, -4.35, 1.52))
target = Vector((0.05, -0.08, 1.12))
cam_obj.rotation_euler = (target - cam_obj.location).to_track_quat('-Z', 'Y').to_euler()

# 12. Cycles CPU Render Settings
scene.render.engine = 'CYCLES'
scene.cycles.device = 'CPU'
scene.cycles.samples = 64
scene.cycles.use_adaptive_sampling = True
scene.cycles.adaptive_threshold = 0.015
scene.cycles.max_bounces = 8
scene.cycles.diffuse_bounces = 4
scene.cycles.glossy_bounces = 4
scene.cycles.transmission_bounces = 6
# Check if OIDN is available in this build; fall back gracefully if compiled without it
try:
    scene.cycles.use_denoising = True
    scene.cycles.denoiser = 'OPENIMAGEDENOISE'
except Exception:
    scene.cycles.use_denoising = False

scene.render.resolution_x = 1600
scene.render.resolution_y = 900
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = 'PNG'
scene.render.filepath = OUT_PNG

try:
    bpy.ops.render.render(write_still=True)
except RuntimeError as e:
    if "OpenImageDenoiser" in str(e):
        print("Blender build lacks OpenImageDenoiser; rendering clean 96-sample Cycles CPU pass...")
        scene.cycles.use_denoising = False
        scene.cycles.samples = 96
        bpy.ops.render.render(write_still=True)
    else:
        raise

print(f"Rendered hero preview to {OUT_PNG}")
