"""
No Way Home — MAP-14 Blender Hero Landmark Generator (Waterfalls & RGM Airport Road)
Usage (headless):
    blender --background --python assets/blender/waterfalls_airport_road/build_waterfalls_landmarks.py

Outputs (1 unit = 1 meter, +Y up on glTF export, PBR Principled BSDF materials):
    - assets/blender/waterfalls_airport_road/rgm_airport_control_tower.glb
    - assets/blender/waterfalls_airport_road/airport_road_welcome_arch.glb
"""
import os
import bpy

OUT_DIR = os.path.dirname(os.path.abspath(__file__))

def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def make_mat(name, rgba, metallic=0.0, roughness=0.7):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    return mat

def assign(obj, mat):
    obj.data.materials.append(mat)

def export_glb(filename):
    path = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_apply=True)
    print(f"Exported {path}")

def build_control_tower():
    clear_scene()
    m_conc = make_mat("ConcreteHarare", (0.76, 0.74, 0.69, 1.0), 0.0, 0.85)
    m_accent = make_mat("ZimOchreTrim", (0.72, 0.42, 0.16, 1.0), 0.1, 0.6)
    m_glass = make_mat("ATCDarkGlass", (0.12, 0.22, 0.28, 1.0), 0.25, 0.12)
    m_metal = make_mat("RadarSteel", (0.82, 0.84, 0.86, 1.0), 0.75, 0.35)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0, 2.0), scale=(14.0, 14.0, 4.0))
    assign(bpy.context.active_object, m_conc)
    bpy.ops.mesh.primitive_cone_add(vertices=8, radius1=4.2, radius2=3.3, depth=20.0, location=(0, 0, 14.0))
    assign(bpy.context.active_object, m_conc)
    bpy.ops.mesh.primitive_cone_add(vertices=8, radius1=3.3, radius2=6.2, depth=2.2, location=(0, 0, 25.1))
    assign(bpy.context.active_object, m_accent)
    bpy.ops.mesh.primitive_cone_add(vertices=8, radius1=5.8, radius2=6.6, depth=4.0, location=(0, 0, 28.2))
    assign(bpy.context.active_object, m_glass)
    bpy.ops.mesh.primitive_cone_add(vertices=8, radius1=6.9, radius2=5.4, depth=1.2, location=(0, 0, 30.8))
    assign(bpy.context.active_object, m_conc)
    bpy.ops.mesh.primitive_cone_add(vertices=12, radius1=1.8, radius2=0.6, depth=2.6, location=(0, 0, 32.7))
    assign(bpy.context.active_object, m_metal)
    export_glb("rgm_airport_control_tower.glb")

def build_welcome_arch():
    clear_scene()
    a_stone = make_mat("GranitePylon", (0.48, 0.46, 0.43, 1.0), 0.0, 0.88)
    a_gold = make_mat("ZimGoldChevron", (0.83, 0.65, 0.21, 1.0), 0.55, 0.32)
    a_roof = make_mat("SteelTruss", (0.20, 0.23, 0.26, 1.0), 0.65, 0.4)

    for x in (-10.5, 10.5):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x, 0, 4.5), scale=(2.2, 2.6, 9.0))
        assign(bpy.context.active_object, a_stone)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0, 8.6), scale=(23.6, 2.2, 1.4))
    assign(bpy.context.active_object, a_roof)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0, 9.6), scale=(14.0, 2.5, 0.7))
    assign(bpy.context.active_object, a_gold)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0, 10.2), scale=(7.5, 2.5, 0.5))
    assign(bpy.context.active_object, a_gold)
    export_glb("airport_road_welcome_arch.glb")

if __name__ == "__main__":
    build_control_tower()
    build_welcome_arch()
