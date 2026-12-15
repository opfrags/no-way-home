"""
No Way Home — MAP-21 Blender Hero Landmark Generator (Budiriro & Glen View District)
Usage (headless):
    blender --background --python assets/blender/budiriro_glen_view/build_budiriro_landmarks.py

Outputs (1 unit = 1 meter, +Y up on glTF export, PBR Principled BSDF materials):
    - assets/blender/budiriro_glen_view/glen_view_complex_hall.glb
    - assets/blender/budiriro_glen_view/budiriro_civic_hall.glb
"""
import os
import bpy
import bmesh

OUT_DIR = os.path.dirname(os.path.abspath(__file__))


def clear_scene():
    """Reset to an empty scene before building each hero landmark."""
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, rgba, metallic=0.0, roughness=0.7):
    """Create a Principled BSDF PBR material compatible with Godot 4.3 glTF import."""
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    return mat


def assign(obj, mat):
    """Assign a PBR material to the active mesh object."""
    obj.data.materials.append(mat)


def add_prism_x(name, x0, x1, z_base, z_peak, y_left, y_peak, y_right, mat):
    """Create a triangular roof prism extruded along X (Blender Z-up -> Godot +Y-up on export)."""
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    bm = bmesh.new()
    v0 = bm.verts.new((x0, y_left, z_base))
    v1 = bm.verts.new((x0, y_right, z_base))
    v2 = bm.verts.new((x0, y_peak, z_peak))
    v3 = bm.verts.new((x1, y_left, z_base))
    v4 = bm.verts.new((x1, y_right, z_base))
    v5 = bm.verts.new((x1, y_peak, z_peak))
    bm.faces.new((v0, v1, v2))
    bm.faces.new((v4, v3, v5))
    bm.faces.new((v0, v2, v5, v3))
    bm.faces.new((v2, v1, v4, v5))
    bm.faces.new((v0, v3, v4, v1))
    bm.to_mesh(mesh)
    bm.free()
    assign(obj, mat)
    return obj


def export_glb(filename):
    """Export the active scene to binary glTF 2.0 (.glb) with +Y up and applied transforms."""
    path = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
    )
    print(f"Exported {path}")


def build_glen_view_complex_hall():
    """Model the Glen View Area 8 open-span furniture workshop & market hall (4 PBR materials)."""
    clear_scene()
    m_roof = make_mat("GalvanizedSawtoothRoof", (0.72, 0.75, 0.78, 1.0), 0.74, 0.35)
    m_steel = make_mat("StructuralSteelFrame", (0.18, 0.21, 0.25, 1.0), 0.70, 0.42)
    m_apron = make_mat("ConcreteLoadingApron", (0.62, 0.60, 0.56, 1.0), 0.0, 0.88)
    m_timber = make_mat("ArtisanTimberRacks", (0.58, 0.37, 0.18, 1.0), 0.02, 0.74)

    # Concrete hall floor slab + front loading apron (Blender Z = Godot +Y)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, 0.12), scale=(26.0, 16.0, 0.24))
    assign(bpy.context.active_object, m_apron)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, -9.5, 0.10), scale=(24.0, 3.0, 0.20))
    assign(bpy.context.active_object, m_apron)

    # Open-span steel columns (24 m x 14 m footprint, 5.2 m eave height)
    for x in (-11.6, -5.8, 0.0, 5.8, 11.6):
        for y in (-6.6, 6.6):
            bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x, y, 2.72), scale=(0.38, 0.38, 5.20))
            assign(bpy.context.active_object, m_steel)

    # Longitudinal eave beams & transverse roof trusses
    for y in (-6.6, 6.6):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, y, 5.35), scale=(23.8, 0.30, 0.32))
        assign(bpy.context.active_object, m_steel)
    for x in (-11.6, -5.8, 0.0, 5.8, 11.6):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x, 0.0, 5.35), scale=(0.26, 13.5, 0.36))
        assign(bpy.context.active_object, m_steel)

    # 3-bay sawtooth galvanized roof
    for idx, (y0, y1) in enumerate(((-7.2, -2.4), (-2.4, 2.4), (2.4, 7.2))):
        add_prism_x(f"SawtoothBay_{idx}", -12.4, 12.4, 5.50, 7.20, y0, y0 + 0.9, y1, m_roof)

    # Artisan timber furniture display racks
    for x in (-8.5, -3.0, 3.0, 8.5):
        for y in (-3.2, 3.2):
            bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x, y, 0.55), scale=(3.6, 1.6, 0.62))
            assign(bpy.context.active_object, m_timber)
            bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x, y + 0.55, 1.35), scale=(3.5, 0.22, 0.98))
            assign(bpy.context.active_object, m_timber)

    export_glb("glen_view_complex_hall.glb")


def build_budiriro_civic_hall():
    """Model the brick-and-plaster Budiriro community civic hall with stepped portico (3 PBR materials)."""
    clear_scene()
    m_brick = make_mat("HarareRedBrickPlaster", (0.64, 0.29, 0.20, 1.0), 0.0, 0.84)
    m_portico = make_mat("SteppedConcretePortico", (0.76, 0.74, 0.70, 1.0), 0.0, 0.82)
    m_tiles = make_mat("PitchedRoofTiles", (0.28, 0.22, 0.20, 1.0), 0.08, 0.68)

    # Plinth & main brick-and-plaster hall volume (18 m x 12 m)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, 0.20), scale=(19.0, 13.0, 0.40))
    assign(bpy.context.active_object, m_portico)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, 3.10), scale=(18.0, 12.0, 5.40))
    assign(bpy.context.active_object, m_brick)

    # Stepped concrete entry portico + four portico columns + fascia canopy
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, -8.2, 0.12), scale=(9.2, 3.6, 0.24))
    assign(bpy.context.active_object, m_portico)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, -7.6, 0.34), scale=(8.4, 2.4, 0.22))
    assign(bpy.context.active_object, m_portico)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, -7.1, 0.54), scale=(7.6, 1.4, 0.20))
    assign(bpy.context.active_object, m_portico)
    for x in (-3.2, -1.1, 1.1, 3.2):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x, -7.9, 2.45), scale=(0.42, 0.42, 4.40))
        assign(bpy.context.active_object, m_portico)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, -7.3, 4.75), scale=(8.2, 2.6, 0.45))
    assign(bpy.context.active_object, m_portico)

    # Pitched gabled roof over main hall & portico pediment
    add_prism_x("MainPitchedRoof", -9.6, 9.6, 5.80, 8.30, -6.6, 0.0, 6.6, m_tiles)
    add_prism_x("PorticoPedimentRoof", -4.2, 4.2, 4.98, 6.10, -8.6, -7.3, -6.0, m_tiles)

    export_glb("budiriro_civic_hall.glb")


if __name__ == "__main__":
    build_glen_view_complex_hall()
    build_budiriro_civic_hall()
