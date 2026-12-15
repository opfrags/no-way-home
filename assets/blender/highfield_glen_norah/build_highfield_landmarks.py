"""
No Way Home — MAP-18 Blender Hero Landmark Generator (Highfield & Glen Norah District)
Usage (headless):
    blender --background --python assets/blender/highfield_glen_norah/build_highfield_landmarks.py

Outputs (1 unit = 1 meter, +Y up on glTF export, PBR Principled BSDF materials):
    - assets/blender/highfield_glen_norah/machipisa_market_hall.glb
    - assets/blender/highfield_glen_norah/gwanzura_stadium_grandstand.glb
"""
import math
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


def build_machipisa_market_hall():
    """Model the historic Highfield Machipisa Market Hall (4 PBR materials, 1 unit = 1m)."""
    clear_scene()
    m_roof = make_mat("CorrugatedRoofSteel", (0.58, 0.62, 0.65, 1.0), 0.72, 0.38)
    m_facade = make_mat("ArchedConcreteFacade", (0.76, 0.72, 0.64, 1.0), 0.0, 0.85)
    m_ochre = make_mat("OchreVerandaColumn", (0.78, 0.46, 0.17, 1.0), 0.05, 0.66)
    m_plinth = make_mat("MarketPlinthSlab", (0.52, 0.50, 0.47, 1.0), 0.0, 0.90)

    # Raised concrete plinth & front steps (Blender Z = Godot +Y)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, 0.25), scale=(24.4, 14.4, 0.5))
    assign(bpy.context.active_object, m_plinth)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, -7.6, 0.12), scale=(22.0, 1.0, 0.24))
    assign(bpy.context.active_object, m_plinth)

    # Concrete rear/gable walls & front cornice fascia
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 5.2, 2.75), scale=(22.0, 0.6, 5.0))
    assign(bpy.context.active_object, m_facade)
    for x in (-10.8, 10.8):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x, 0.5, 2.75), scale=(0.6, 9.6, 5.0))
        assign(bpy.context.active_object, m_facade)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, -4.1, 4.75), scale=(22.0, 0.6, 1.0))
    assign(bpy.context.active_object, m_facade)

    # Six facade piers forming five arched market bays
    for x in (-10.0, -6.0, -2.0, 2.0, 6.0, 10.0):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x, -4.1, 2.5), scale=(0.75, 0.65, 4.5))
        assign(bpy.context.active_object, m_facade)
    for x in (-8.0, -4.0, 0.0, 4.0, 8.0):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x, -4.1, 4.15), scale=(3.2, 0.55, 0.45))
        assign(bpy.context.active_object, m_facade)

    # Ochre veranda colonnade & fascia beam
    for x in (-10.0, -6.0, -2.0, 2.0, 6.0, 10.0):
        bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.24, depth=3.8, location=(x, -6.5, 2.15))
        assign(bpy.context.active_object, m_ochre)
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x, -6.5, 0.65), scale=(0.65, 0.65, 0.8))
        assign(bpy.context.active_object, m_ochre)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, -6.5, 4.15), scale=(21.4, 0.45, 0.35))
    assign(bpy.context.active_object, m_ochre)

    # Pitched corrugated roof planes, ridge cap, and front veranda awning
    pitch = math.radians(18.0)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 2.8, 6.45), scale=(23.6, 6.8, 0.18), rotation=(-pitch, 0.0, 0.0))
    assign(bpy.context.active_object, m_roof)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, -2.8, 6.45), scale=(23.6, 6.8, 0.18), rotation=(pitch, 0.0, 0.0))
    assign(bpy.context.active_object, m_roof)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, 7.52), scale=(23.8, 0.45, 0.26))
    assign(bpy.context.active_object, m_roof)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, -5.6, 4.45), scale=(23.2, 3.2, 0.14), rotation=(math.radians(8.0), 0.0, 0.0))
    assign(bpy.context.active_object, m_roof)

    export_glb("machipisa_market_hall.glb")


def build_gwanzura_stadium_grandstand():
    """Model the Gwanzura Stadium tiered concrete grandstand & floodlight towers (3 PBR materials)."""
    clear_scene()
    m_concrete = make_mat("TieredConcreteBowl", (0.66, 0.64, 0.60, 1.0), 0.0, 0.88)
    m_awning = make_mat("CantileveredAwningSteel", (0.24, 0.34, 0.44, 1.0), 0.70, 0.38)
    m_towers = make_mat("FloodlightTowerMast", (0.78, 0.80, 0.82, 1.0), 0.82, 0.28)

    # Foundation slab, rear backing wall, wing walls, and 8 stepped concrete seating tiers
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, 0.35), scale=(36.4, 14.4, 0.7))
    assign(bpy.context.active_object, m_concrete)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 6.6, 4.8), scale=(36.0, 0.8, 9.0))
    assign(bpy.context.active_object, m_concrete)
    for x in (-17.7, 17.7):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x, 1.0, 3.6), scale=(0.6, 12.2, 6.6))
        assign(bpy.context.active_object, m_concrete)
    for tier in range(8):
        z_h = 0.9 + tier * 0.75
        y_pos = -5.4 + tier * 1.45
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, y_pos, z_h * 0.5 + 0.35), scale=(35.0, 1.45, z_h))
        assign(bpy.context.active_object, m_concrete)

    # Cantilevered steel awning roof deck, fascia, rear stanchions, and support ribs
    tilt = math.radians(-6.0)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.4, 10.6), scale=(37.2, 13.8, 0.24), rotation=(tilt, 0.0, 0.0))
    assign(bpy.context.active_object, m_awning)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, -6.3, 11.35), scale=(37.2, 0.28, 0.55))
    assign(bpy.context.active_object, m_awning)
    for x in (-16.0, -10.6, -5.3, 0.0, 5.3, 10.6, 16.0):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x, 6.2, 5.4), scale=(0.45, 0.55, 10.2))
        assign(bpy.context.active_object, m_awning)
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x, 0.4, 10.15), scale=(0.28, 13.4, 0.55), rotation=(tilt, 0.0, 0.0))
        assign(bpy.context.active_object, m_awning)

    # Twin 20m floodlight towers flanking the grandstand
    for sx in (-19.8, 19.8):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(sx, 5.5, 0.8), scale=(2.0, 2.0, 1.6))
        assign(bpy.context.active_object, m_towers)
        bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.36, depth=18.8, location=(sx, 5.5, 10.8))
        assign(bpy.context.active_object, m_towers)
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(sx, 4.6, 19.6), scale=(4.2, 0.6, 1.8), rotation=(math.radians(18.0), 0.0, 0.0))
        assign(bpy.context.active_object, m_towers)
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(sx, 5.1, 19.6), scale=(4.4, 1.1, 0.25))
        assign(bpy.context.active_object, m_towers)

    export_glb("gwanzura_stadium_grandstand.glb")


if __name__ == "__main__":
    build_machipisa_market_hall()
    build_gwanzura_stadium_grandstand()
