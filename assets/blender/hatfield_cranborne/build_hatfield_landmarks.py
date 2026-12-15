"""
No Way Home — MAP-17 Blender Hero Landmark Generator (Hatfield & Cranborne District)
Usage (headless):
    blender --background --python assets/blender/hatfield_cranborne/build_hatfield_landmarks.py

Outputs (1 unit = 1 meter, +Y up on glTF export, PBR Principled BSDF materials):
    - assets/blender/hatfield_cranborne/kilwinning_market_canopy.glb
    - assets/blender/hatfield_cranborne/cranborne_clock_monument.glb
"""
import os
import bpy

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


def build_kilwinning_market_canopy():
    """Model the Harare peri-urban steel-truss open-air market canopy (4 PBR materials)."""
    clear_scene()
    m_roof = make_mat("GalvanizedRoofSteel", (0.70, 0.73, 0.76, 1.0), 0.72, 0.36)
    m_truss = make_mat("TrussDarkSteel", (0.20, 0.23, 0.26, 1.0), 0.68, 0.42)
    m_plinth = make_mat("ConcreteVendorPlinth", (0.64, 0.62, 0.58, 1.0), 0.0, 0.88)
    m_ochre = make_mat("HarareOchrePillar", (0.76, 0.44, 0.16, 1.0), 0.05, 0.68)

    # Four ochre corner pillars (16 m x 10 m canopy footprint, 4.6 m tall; Blender Z = Godot +Y)
    for x in (-7.6, 7.6):
        for y in (-4.6, 4.6):
            bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x, y, 2.3), scale=(0.6, 0.6, 4.6))
            assign(bpy.context.active_object, m_ochre)

    # Two mid-span steel columns
    for y in (-4.6, 4.6):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, y, 2.3), scale=(0.35, 0.35, 4.6))
        assign(bpy.context.active_object, m_truss)

    # Longitudinal and transverse steel roof trusses
    for y in (-4.6, 0.0, 4.6):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, y, 4.65), scale=(15.8, 0.28, 0.35))
        assign(bpy.context.active_object, m_truss)
    for x in (-7.6, -3.8, 0.0, 3.8, 7.6):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x, 0.0, 4.95), scale=(0.25, 9.6, 0.45))
        assign(bpy.context.active_object, m_truss)

    # Corrugated galvanized roof deck + 9 raised roof ribs
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, 5.25), scale=(17.2, 10.8, 0.16))
    assign(bpy.context.active_object, m_roof)
    for i in range(-4, 5):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(i * 2.0, 0.0, 5.42), scale=(0.24, 10.8, 0.18))
        assign(bpy.context.active_object, m_roof)

    # Concrete vendor plinths + market slab
    for x in (-4.0, 4.0):
        for y in (-2.2, 2.2):
            bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x, y, 0.45), scale=(5.2, 1.55, 0.90))
            assign(bpy.context.active_object, m_plinth)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, 0.06), scale=(16.4, 10.0, 0.12))
    assign(bpy.context.active_object, m_plinth)

    export_glb("kilwinning_market_canopy.glb")


def build_cranborne_clock_monument():
    """Model the stone-clad roundabout clock tower monument (3 PBR materials)."""
    clear_scene()
    m_granite = make_mat("SteppedGraniteBase", (0.45, 0.44, 0.42, 1.0), 0.05, 0.86)
    m_stone = make_mat("CranborneStoneCladding", (0.74, 0.70, 0.62, 1.0), 0.0, 0.82)
    m_brass = make_mat("MonumentBrassClock", (0.82, 0.64, 0.22, 1.0), 0.82, 0.28)

    # 3-tier stepped granite base
    for z, w in ((0.30, 7.6), (0.90, 6.0), (1.50, 4.6)):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, z), scale=(w, w, 0.60))
        assign(bpy.context.active_object, m_granite)

    # Stone-clad main shaft, cornice bands, and upper clock belfry
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, 5.20), scale=(3.2, 3.2, 6.80))
    assign(bpy.context.active_object, m_stone)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, 8.75), scale=(3.6, 3.6, 0.30))
    assign(bpy.context.active_object, m_granite)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, 10.40), scale=(2.8, 2.8, 3.00))
    assign(bpy.context.active_object, m_stone)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, 12.05), scale=(3.3, 3.3, 0.30))
    assign(bpy.context.active_object, m_granite)

    # Pyramidal stone cap + brass finial
    bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=1.65, radius2=0.35, depth=1.80, location=(0.0, 0.0, 13.10))
    assign(bpy.context.active_object, m_stone)
    bpy.ops.mesh.primitive_cone_add(vertices=8, radius1=0.16, radius2=0.03, depth=0.90, location=(0.0, 0.0, 14.45))
    assign(bpy.context.active_object, m_brass)

    # Four brass clock faces (N/S/E/W)
    for loc, scl in (
        ((0.0, 1.46, 10.40), (1.55, 0.14, 1.55)),
        ((0.0, -1.46, 10.40), (1.55, 0.14, 1.55)),
        ((1.46, 0.0, 10.40), (0.14, 1.55, 1.55)),
        ((-1.46, 0.0, 10.40), (0.14, 1.55, 1.55)),
    ):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, scale=scl)
        assign(bpy.context.active_object, m_brass)

    export_glb("cranborne_clock_monument.glb")


if __name__ == "__main__":
    build_kilwinning_market_canopy()
    build_cranborne_clock_monument()
