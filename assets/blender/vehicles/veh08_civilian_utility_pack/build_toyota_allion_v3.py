import bpy
import bmesh
import math
import mathutils
import os

BASE_GLB = "/tmp/veh_v3/openx/extracted/vehicles/toyota_corolla_2014/toyota_corolla_2014.glb"
FRONT_PLATE_IMG = "/tmp/veh_v3/toyota_allion/plate_front_afp8823.png"
REAR_PLATE_IMG = "/tmp/veh_v3/toyota_allion/plate_rear_afp8823.png"

OUT_DIR = "/working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d/output/batch3_cars_v3"
os.makedirs(OUT_DIR, exist_ok=True)
OUT_GLB = os.path.join(OUT_DIR, "veh08_toyota_allion.glb")
OUT_PNG = os.path.join(OUT_DIR, "preview_veh08_toyota_allion_v3.png")


def set_bsdf_input(bsdf, names, value):
    if isinstance(names, str):
        names = [names]
    for name in names:
        if name in bsdf.inputs:
            bsdf.inputs[name].default_value = value
            return True
    return False


def get_or_create_bsdf(mat):
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (300, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (0, 0)
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return bsdf, nt


def customize_materials():
    mats = bpy.data.materials

    # 1. Deep sapphire metallic blue automotive clearcoat paint
    if "Body" in mats:
        bsdf, _ = get_or_create_bsdf(mats["Body"])
        set_bsdf_input(bsdf, "Base Color", (0.005, 0.025, 0.145, 1.0))
        set_bsdf_input(bsdf, "Metallic", 0.78)
        set_bsdf_input(bsdf, "Roughness", 0.20)
        set_bsdf_input(bsdf, ["Clearcoat", "Coat Weight"], 1.0)
        set_bsdf_input(bsdf, ["Clearcoat Roughness", "Coat Roughness"], 0.03)
        set_bsdf_input(bsdf, ["Specular", "Specular IOR Level"], 0.65)
        set_bsdf_input(bsdf, "IOR", 1.50)

    # 2. Mirror Chrome (grille slats, Toyota emblem, trunk garnish)
    if "Chrome" in mats:
        bsdf, _ = get_or_create_bsdf(mats["Chrome"])
        set_bsdf_input(bsdf, "Base Color", (0.93, 0.95, 0.97, 1.0))
        set_bsdf_input(bsdf, "Metallic", 1.0)
        set_bsdf_input(bsdf, "Roughness", 0.05)

    if "Chrome_Satin" in mats:
        bsdf, _ = get_or_create_bsdf(mats["Chrome_Satin"])
        set_bsdf_input(bsdf, "Base Color", (0.76, 0.78, 0.81, 1.0))
        set_bsdf_input(bsdf, "Metallic", 0.95)
        set_bsdf_input(bsdf, "Roughness", 0.22)

    # 3. Dark tinted cabin windows with realistic sky reflection
    if "Body_Glass" in mats:
        m = mats["Body_Glass"]
        m.blend_method = 'BLEND'
        bsdf, _ = get_or_create_bsdf(m)
        set_bsdf_input(bsdf, "Base Color", (0.003, 0.006, 0.010, 1.0))
        set_bsdf_input(bsdf, "Metallic", 0.18)
        set_bsdf_input(bsdf, "Roughness", 0.008)
        set_bsdf_input(bsdf, "IOR", 1.52)
        set_bsdf_input(bsdf, ["Specular", "Specular IOR Level"], 1.0)
        set_bsdf_input(bsdf, ["Clearcoat", "Coat Weight"], 1.0)
        set_bsdf_input(bsdf, ["Clearcoat Roughness", "Coat Roughness"], 0.005)
        set_bsdf_input(bsdf, "Alpha", 0.88)

    # 4. Crystal-clear glass headlight lenses
    if "Lens_Clear" in mats:
        m = mats["Lens_Clear"]
        m.blend_method = 'BLEND'
        bsdf, _ = get_or_create_bsdf(m)
        set_bsdf_input(bsdf, "Base Color", (0.92, 0.96, 1.0, 1.0))
        set_bsdf_input(bsdf, "Metallic", 0.0)
        set_bsdf_input(bsdf, "Roughness", 0.01)
        set_bsdf_input(bsdf, "IOR", 1.50)
        set_bsdf_input(bsdf, "Transmission", 0.98)
        set_bsdf_input(bsdf, ["Specular", "Specular IOR Level"], 0.90)
        set_bsdf_input(bsdf, ["Clearcoat", "Coat Weight"], 1.0)
        set_bsdf_input(bsdf, ["Clearcoat Roughness", "Coat Roughness"], 0.008)
        set_bsdf_input(bsdf, "Alpha", 0.14)

    # 5. Reflectors & Lamps
    if "Reflector" in mats:
        bsdf, _ = get_or_create_bsdf(mats["Reflector"])
        set_bsdf_input(bsdf, "Base Color", (0.95, 0.96, 0.98, 1.0))
        set_bsdf_input(bsdf, "Metallic", 1.0)
        set_bsdf_input(bsdf, "Roughness", 0.04)

    if "Lamp_White" in mats:
        bsdf, _ = get_or_create_bsdf(mats["Lamp_White"])
        set_bsdf_input(bsdf, "Base Color", (0.95, 0.98, 1.0, 1.0))
        set_bsdf_input(bsdf, "Metallic", 0.1)
        set_bsdf_input(bsdf, "Roughness", 0.06)
        set_bsdf_input(bsdf, ["Emission", "Emission Color"], (0.90, 0.96, 1.0, 1.0))
        set_bsdf_input(bsdf, "Emission Strength", 1.8)

    if "Lamp_Red" in mats:
        bsdf, _ = get_or_create_bsdf(mats["Lamp_Red"])
        set_bsdf_input(bsdf, "Base Color", (0.68, 0.01, 0.01, 1.0))
        set_bsdf_input(bsdf, "Metallic", 0.05)
        set_bsdf_input(bsdf, "Roughness", 0.05)
        set_bsdf_input(bsdf, ["Clearcoat", "Coat Weight"], 1.0)
        set_bsdf_input(bsdf, ["Clearcoat Roughness", "Coat Roughness"], 0.02)
        set_bsdf_input(bsdf, ["Emission", "Emission Color"], (0.75, 0.01, 0.01, 1.0))
        set_bsdf_input(bsdf, "Emission Strength", 0.45)

    if "Reflector_Red" in mats:
        bsdf, _ = get_or_create_bsdf(mats["Reflector_Red"])
        set_bsdf_input(bsdf, "Base Color", (0.58, 0.01, 0.01, 1.0))
        set_bsdf_input(bsdf, "Metallic", 0.25)
        set_bsdf_input(bsdf, "Roughness", 0.08)
        set_bsdf_input(bsdf, ["Clearcoat", "Coat Weight"], 1.0)

    if "Lamp_Amber" in mats:
        bsdf, _ = get_or_create_bsdf(mats["Lamp_Amber"])
        set_bsdf_input(bsdf, "Base Color", (0.95, 0.28, 0.01, 1.0))
        set_bsdf_input(bsdf, "Roughness", 0.08)
        set_bsdf_input(bsdf, ["Clearcoat", "Coat Weight"], 1.0)

    # 6. Polished 5-spoke silver alloy wheels, brake discs, matte rubber tires
    if "Rim" in mats:
        bsdf, _ = get_or_create_bsdf(mats["Rim"])
        set_bsdf_input(bsdf, "Base Color", (0.85, 0.87, 0.90, 1.0))
        set_bsdf_input(bsdf, "Metallic", 0.95)
        set_bsdf_input(bsdf, "Roughness", 0.11)
        set_bsdf_input(bsdf, ["Clearcoat", "Coat Weight"], 0.5)
        set_bsdf_input(bsdf, ["Clearcoat Roughness", "Coat Roughness"], 0.04)

    if "Brake_Disc" in mats:
        bsdf, _ = get_or_create_bsdf(mats["Brake_Disc"])
        set_bsdf_input(bsdf, "Base Color", (0.48, 0.49, 0.51, 1.0))
        set_bsdf_input(bsdf, "Metallic", 0.92)
        set_bsdf_input(bsdf, "Roughness", 0.30)

    if "Tire" in mats:
        bsdf, _ = get_or_create_bsdf(mats["Tire"])
        set_bsdf_input(bsdf, "Base Color", (0.014, 0.014, 0.016, 1.0))
        set_bsdf_input(bsdf, "Metallic", 0.0)
        set_bsdf_input(bsdf, "Roughness", 0.82)
        set_bsdf_input(bsdf, ["Specular", "Specular IOR Level"], 0.25)

    # 7. Exterior/interior trim & mirror
    if "Black_Plastic" in mats:
        bsdf, _ = get_or_create_bsdf(mats["Black_Plastic"])
        set_bsdf_input(bsdf, "Base Color", (0.022, 0.022, 0.024, 1.0))
        set_bsdf_input(bsdf, "Metallic", 0.0)
        set_bsdf_input(bsdf, "Roughness", 0.36)

    if "Black_Matte" in mats:
        bsdf, _ = get_or_create_bsdf(mats["Black_Matte"])
        set_bsdf_input(bsdf, "Base Color", (0.016, 0.016, 0.018, 1.0))
        set_bsdf_input(bsdf, "Metallic", 0.0)
        set_bsdf_input(bsdf, "Roughness", 0.78)

    if "Mirror_Glass" in mats:
        bsdf, _ = get_or_create_bsdf(mats["Mirror_Glass"])
        set_bsdf_input(bsdf, "Base Color", (0.95, 0.96, 0.98, 1.0))
        set_bsdf_input(bsdf, "Metallic", 1.0)
        set_bsdf_input(bsdf, "Roughness", 0.02)

    if "Seat_Fabric" in mats:
        bsdf, _ = get_or_create_bsdf(mats["Seat_Fabric"])
        set_bsdf_input(bsdf, "Base Color", (0.035, 0.035, 0.038, 1.0))
        set_bsdf_input(bsdf, "Roughness", 0.90)

    if "Grey_Plastic" in mats:
        bsdf, _ = get_or_create_bsdf(mats["Grey_Plastic"])
        set_bsdf_input(bsdf, "Base Color", (0.065, 0.065, 0.070, 1.0))
        set_bsdf_input(bsdf, "Roughness", 0.65)


def make_plate_material(name, img_path):
    mat = bpy.data.materials.new(name=name)
    bsdf, nt = get_or_create_bsdf(mat)
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.location = (-320, 100)
    img = bpy.data.images.load(img_path, check_existing=True)
    img.pack()
    tex.image = img
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    set_bsdf_input(bsdf, "Metallic", 0.12)
    set_bsdf_input(bsdf, "Roughness", 0.24)
    set_bsdf_input(bsdf, ["Clearcoat", "Coat Weight"], 0.45)
    set_bsdf_input(bsdf, ["Clearcoat Roughness", "Coat Roughness"], 0.08)
    return mat


def create_zimbabwe_plate(name, img_path, center, width, height, facing_front=True, tilt_rad=0.0):
    mat_plate = make_plate_material(f"Mat_{name}", img_path)
    mat_frame = bpy.data.materials.get("Black_Plastic")

    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)

    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    hw = width * 0.5
    hh = height * 0.5
    # Slight backing box (depth 0.008m) in Black_Plastic + slightly proud textured plate face
    d_back = -0.008 if facing_front else 0.008
    d_face = 0.002 if facing_front else -0.002
    fw = hw + 0.008
    fh = hh + 0.008

    # Backing surround box (material index 1 = Black_Plastic)
    b_verts = [
        bm.verts.new((d_back, -fw, -fh)),
        bm.verts.new((d_back, +fw, -fh)),
        bm.verts.new((d_back, +fw, +fh)),
        bm.verts.new((d_back, -fw, +fh)),
        bm.verts.new((0.0, -fw, -fh)),
        bm.verts.new((0.0, +fw, -fh)),
        bm.verts.new((0.0, +fw, +fh)),
        bm.verts.new((0.0, -fw, +fh)),
    ]
    if facing_front:
        box_faces = [
            (b_verts[4], b_verts[5], b_verts[6], b_verts[7]),
            (b_verts[3], b_verts[2], b_verts[1], b_verts[0]),
            (b_verts[0], b_verts[1], b_verts[5], b_verts[4]),
            (b_verts[1], b_verts[2], b_verts[6], b_verts[5]),
            (b_verts[2], b_verts[3], b_verts[7], b_verts[6]),
            (b_verts[3], b_verts[0], b_verts[4], b_verts[7]),
        ]
    else:
        box_faces = [
            (b_verts[7], b_verts[6], b_verts[5], b_verts[4]),
            (b_verts[0], b_verts[1], b_verts[2], b_verts[3]),
            (b_verts[4], b_verts[5], b_verts[1], b_verts[0]),
            (b_verts[5], b_verts[6], b_verts[2], b_verts[1]),
            (b_verts[6], b_verts[7], b_verts[3], b_verts[2]),
            (b_verts[7], b_verts[4], b_verts[0], b_verts[3]),
        ]
    for fverts in box_faces:
        f = bm.faces.new(fverts)
        f.material_index = 1

    # Textured license plate face (material index 0 = mat_plate)
    if facing_front:
        # Viewer stands at +X looking -X: viewer left = -Y, viewer right = +Y
        p_verts = [
            bm.verts.new((d_face, -hw, -hh)),  # BL (u=0, v=0)
            bm.verts.new((d_face, +hw, -hh)),  # BR (u=1, v=0)
            bm.verts.new((d_face, +hw, +hh)),  # TR (u=1, v=1)
            bm.verts.new((d_face, -hw, +hh)),  # TL (u=0, v=1)
        ]
    else:
        # Viewer stands at -X looking +X: viewer left = +Y, viewer right = -Y
        p_verts = [
            bm.verts.new((d_face, +hw, -hh)),  # BL (u=0, v=0)
            bm.verts.new((d_face, -hw, -hh)),  # BR (u=1, v=0)
            bm.verts.new((d_face, -hw, +hh)),  # TR (u=1, v=1)
            bm.verts.new((d_face, +hw, +hh)),  # TL (u=0, v=1)
        ]

    pf = bm.faces.new(p_verts)
    pf.material_index = 0
    uvs = [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]
    for loop, uv in zip(pf.loops, uvs):
        loop[uv_layer].uv = uv

    bm.to_mesh(mesh)
    bm.free()

    mesh.materials.append(mat_plate)
    mesh.materials.append(mat_frame)

    obj.location = center
    obj.rotation_euler = (0.0, tilt_rad, 0.0)
    return obj


def build_vehicle():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=BASE_GLB)

    # Remove old EU license plates cleanly
    for old_name in ("License_Plate_0", "License_Plate_1"):
        obj = bpy.data.objects.get(old_name)
        if obj:
            bpy.data.objects.remove(obj, do_unlink=True)

    # Smooth shading with auto-smooth on all meshes
    for obj in bpy.data.objects:
        if obj.type == 'MESH':
            mesh = obj.data
            for p in mesh.polygons:
                p.use_smooth = True
            mesh.use_auto_smooth = True
            mesh.auto_smooth_angle = math.radians(35.0)

    # Upgrade all materials to Harare Toyota Allion T260 spec
    customize_materials()

    # Mount flush Zimbabwe license plates ("AFP 8823")
    # Front recess: min=[2.2943, -0.2775, 0.4062] max=[2.3034, 0.2775, 0.5264], normal=[0.997, 0, 0.075]
    front_center = (2.299, 0.0, 0.466)
    front_tilt = -math.atan2(0.075, 0.997)
    front_plate = create_zimbabwe_plate(
        "Zimbabwe_Plate_Front_AFP8823",
        FRONT_PLATE_IMG,
        front_center,
        width=0.545,
        height=0.118,
        facing_front=True,
        tilt_rad=front_tilt,
    )

    # Rear recess: min=[-2.2518, -0.2775, 0.7377] max=[-2.2298, 0.2775, 0.8562], normal=[-0.983, 0, 0.182]
    rear_center = (-2.241, 0.0, 0.797)
    rear_tilt = math.atan2(0.182, 0.983)
    rear_plate = create_zimbabwe_plate(
        "Zimbabwe_Plate_Rear_AFP8823",
        REAR_PLATE_IMG,
        rear_center,
        width=0.545,
        height=0.118,
        facing_front=False,
        tilt_rad=rear_tilt,
    )

    # Verify Z=0 grounding across all vehicle meshes
    bpy.context.view_layer.update()
    min_z = 1e9
    for obj in bpy.data.objects:
        if obj.type == 'MESH':
            for c in obj.bound_box:
                wz = (obj.matrix_world @ mathutils.Vector(c)).z
                if wz < min_z:
                    min_z = wz
    print(f"Vehicle min Z before grounding check: {min_z:.6f}")
    if abs(min_z) > 1e-4:
        for obj in bpy.data.objects:
            if obj.parent is None:
                obj.location.z -= min_z
        bpy.context.view_layer.update()
        print(f"Shifted root objects by {-min_z:.6f} to ground at Z=0")

    # Export clean GLB (vehicle only, no ground plane / lights / camera)
    bpy.ops.export_scene.gltf(
        filepath=OUT_GLB,
        export_format='GLB',
        export_materials='EXPORT',
        export_texcoords=True,
        export_normals=True,
        export_yup=True,
    )
    print(f"Exported GLB to {OUT_GLB} ({os.path.getsize(OUT_GLB) / 1024:.1f} KB)")


def add_harare_asphalt():
    bpy.ops.mesh.primitive_plane_add(size=80.0, location=(0.0, 0.0, 0.0))
    ground = bpy.context.active_object
    ground.name = "Harare_Asphalt_Ground"

    mat = bpy.data.materials.new("Harare_Asphalt_Mat")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (600, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (300, 0)

    tex_coord = nt.nodes.new("ShaderNodeTexCoord")
    tex_coord.location = (-800, 0)

    # Macro tonal variation (sun-baked weathered tarmac patches)
    noise_macro = nt.nodes.new("ShaderNodeTexNoise")
    noise_macro.location = (-500, 200)
    noise_macro.inputs["Scale"].default_value = 0.65
    noise_macro.inputs["Detail"].default_value = 6.0
    noise_macro.inputs["Roughness"].default_value = 0.65

    # Fine asphalt aggregate grain
    noise_fine = nt.nodes.new("ShaderNodeTexNoise")
    noise_fine.location = (-500, -100)
    noise_fine.inputs["Scale"].default_value = 65.0
    noise_fine.inputs["Detail"].default_value = 10.0
    noise_fine.inputs["Roughness"].default_value = 0.72

    # Micro gravel Voronoi
    vor = nt.nodes.new("ShaderNodeTexVoronoi")
    vor.location = (-500, -340)
    vor.inputs["Scale"].default_value = 180.0

    # Color ramp for realistic warm-grey Harare asphalt
    ramp_col = nt.nodes.new("ShaderNodeValToRGB")
    ramp_col.location = (-180, 220)
    ramp_col.color_ramp.elements[0].position = 0.25
    ramp_col.color_ramp.elements[0].color = (0.022, 0.022, 0.024, 1.0)
    ramp_col.color_ramp.elements[1].position = 0.78
    ramp_col.color_ramp.elements[1].color = (0.052, 0.050, 0.048, 1.0)

    # Mix fine grain into base color
    mix_col = nt.nodes.new("ShaderNodeMixRGB")
    mix_col.blend_type = 'MULTIPLY'
    mix_col.inputs["Fac"].default_value = 0.35
    mix_col.location = (60, 180)

    ramp_fine = nt.nodes.new("ShaderNodeValToRGB")
    ramp_fine.location = (-180, -40)
    ramp_fine.color_ramp.elements[0].position = 0.2
    ramp_fine.color_ramp.elements[0].color = (0.65, 0.63, 0.60, 1.0)
    ramp_fine.color_ramp.elements[1].position = 0.8
    ramp_fine.color_ramp.elements[1].color = (1.0, 0.98, 0.95, 1.0)

    # Roughness variation (0.72 - 0.90)
    map_rough = nt.nodes.new("ShaderNodeMapRange")
    map_rough.location = (40, -60)
    map_rough.inputs["From Min"].default_value = 0.25
    map_rough.inputs["From Max"].default_value = 0.75
    map_rough.inputs["To Min"].default_value = 0.70
    map_rough.inputs["To Max"].default_value = 0.90

    # Asphalt bump
    bump = nt.nodes.new("ShaderNodeBump")
    bump.location = (80, -280)
    bump.inputs["Strength"].default_value = 0.28
    bump.inputs["Distance"].default_value = 0.008

    nt.links.new(tex_coord.outputs["Object"], noise_macro.inputs["Vector"])
    nt.links.new(tex_coord.outputs["Object"], noise_fine.inputs["Vector"])
    nt.links.new(tex_coord.outputs["Object"], vor.inputs["Vector"])

    nt.links.new(noise_macro.outputs["Fac"], ramp_col.inputs["Fac"])
    nt.links.new(noise_fine.outputs["Fac"], ramp_fine.inputs["Fac"])
    nt.links.new(ramp_col.outputs["Color"], mix_col.inputs["Color1"])
    nt.links.new(ramp_fine.outputs["Color"], mix_col.inputs["Color2"])
    nt.links.new(mix_col.outputs["Color"], bsdf.inputs["Base Color"])

    nt.links.new(noise_macro.outputs["Fac"], map_rough.inputs["Value"])
    nt.links.new(map_rough.outputs["Result"], bsdf.inputs["Roughness"])

    nt.links.new(vor.outputs["Distance"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])

    set_bsdf_input(bsdf, ["Specular", "Specular IOR Level"], 0.35)
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    ground.data.materials.append(mat)
    return ground


def setup_scene_and_render():
    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    scene.cycles.device = 'CPU'
    scene.cycles.samples = 64
    scene.cycles.use_denoising = True
    try:
        scene.cycles.denoiser = 'OPENIMAGEDENOISE'
    except TypeError:
        scene.cycles.use_denoising = False
        print("Note: OPENIMAGEDENOISE not compiled into this Blender build; rendering 64 samples without OIDN.")
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.035
    scene.cycles.adaptive_min_samples = 16
    scene.cycles.max_bounces = 4
    scene.cycles.diffuse_bounces = 2
    scene.cycles.glossy_bounces = 3
    scene.cycles.transmission_bounces = 4
    scene.cycles.transparent_max_bounces = 4
    scene.cycles.caustics_reflective = False
    scene.cycles.caustics_refractive = False
    scene.cycles.sample_clamp_indirect = 5.0

    # Filmic Medium High Contrast
    scene.view_settings.view_transform = 'Filmic'
    scene.view_settings.look = 'Medium High Contrast'
    scene.view_settings.exposure = -1.65
    scene.view_settings.gamma = 1.0

    # Resolution 1600x900
    scene.render.resolution_x = 1600
    scene.render.resolution_y = 900
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = 'PNG'
    scene.render.filepath = OUT_PNG

    # Nishita Sky Texture (sun_elevation = 32 deg)
    world = bpy.data.worlds.new("Harare_Nishita_World")
    scene.world = world
    world.use_nodes = True
    nt = world.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputWorld")
    out.location = (300, 0)
    bg = nt.nodes.new("ShaderNodeBackground")
    bg.location = (100, 0)
    bg.inputs["Strength"].default_value = 0.25

    sky = nt.nodes.new("ShaderNodeTexSky")
    sky.location = (-200, 0)
    sky.sky_type = 'NISHITA'
    sky.sun_disc = True
    sky.sun_size = math.radians(0.545)
    sky.sun_intensity = 1.0
    sky.sun_elevation = math.radians(32.0)
    # Position sun so it illuminates the front-right 3/4 side, hood, grille, and front plate cleanly
    sky.sun_rotation = math.radians(142.0)
    sky.altitude = 1490.0  # Harare altitude ~1490m!
    sky.air_density = 1.0
    sky.dust_density = 1.15
    sky.ozone_density = 1.0

    nt.links.new(sky.outputs["Color"], bg.inputs["Color"])
    nt.links.new(bg.outputs["Background"], out.inputs["Surface"])

    # Add Harare asphalt road plane
    add_harare_asphalt()

    # Hero Front-3/4 Camera (automotive 58mm lens, low dynamic angle)
    cam_data = bpy.data.cameras.new("Hero_Camera")
    cam_data.lens = 54.0
    cam_data.sensor_width = 36.0
    cam_data.clip_start = 0.1
    cam_data.clip_end = 200.0
    cam_obj = bpy.data.objects.new("Hero_Camera", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    scene.camera = cam_obj

    # Front-3/4 view showing front grille, readable AFP 8823 plate, sapphire hood, and full side profile
    cam_loc = mathutils.Vector((5.75, -3.85, 1.32))
    target = mathutils.Vector((0.12, -0.02, 0.60))
    cam_obj.location = cam_loc
    direction = target - cam_loc
    cam_obj.rotation_euler = direction.to_track_quat('-Z', 'Y').to_euler()

    print("Starting Cycles 1600x900 64-sample render...")
    bpy.ops.render.render(write_still=True)
    print(f"Render saved to {OUT_PNG} ({os.path.getsize(OUT_PNG) / 1024:.1f} KB)")


if __name__ == "__main__":
    build_vehicle()
    setup_scene_and_render()
