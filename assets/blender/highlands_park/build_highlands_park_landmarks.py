"""Headless Blender (bpy) generator for MAP-05 — Highlands Park hero landmarks.
Run with: blender --background --python <this_script.py>
"""
import os, bpy

OUT_DIR = os.path.dirname(os.path.abspath(__file__))

def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def add_box(name, loc, size, mat):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = size
    obj.data.materials.append(mat)
    return obj

def make_mat(name, rgba, metallic=0.1, roughness=0.6):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = rgba
        bsdf.inputs["Metallic"].default_value = metallic
        bsdf.inputs["Roughness"].default_value = roughness
    return m

def build_highlands_park_mall_pavilion():
    clear_scene()
    mat_mall_hall = make_mat("mall_hall_mat", (0.84, 0.8, 0.74, 1.0), 0.08, 0.65)
    add_box("mall_hall_0", (0, 0, 4.5), (52, 26, 9), mat_mall_hall)
    add_box("mall_hall_1", (-20, -10, 5.5), (14, 12, 11), mat_mall_hall)
    add_box("mall_hall_2", (20, -10, 5.5), (14, 12, 11), mat_mall_hall)
    mat_pitched_roof = make_mat("pitched_roof_mat", (0.28, 0.34, 0.38, 1.0), 0.35, 0.5)
    add_box("pitched_roof_0", (0, 0, 10.2), (54, 28, 2.4), mat_pitched_roof)
    mat_glass_atrium = make_mat("glass_atrium_mat", (0.2, 0.34, 0.42, 0.9), 0.6, 0.18)
    add_box("glass_atrium_0", (0, -13.3, 4.2), (20, 0.5, 7.5), mat_glass_atrium)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT_DIR, "highlands_park_mall_pavilion.glb"), export_format="GLB")

def build_highlands_enterprise_gate():
    clear_scene()
    mat_stone_pillars = make_mat("stone_pillars_mat", (0.64, 0.58, 0.5, 1.0), 0.05, 0.85)
    add_box("stone_pillars_0", (-7, 0, 3.0), (2.2, 2.2, 6), mat_stone_pillars)
    add_box("stone_pillars_1", (7, 0, 3.0), (2.2, 2.2, 6), mat_stone_pillars)
    mat_cantilever_canopy = make_mat("cantilever_canopy_mat", (0.22, 0.24, 0.26, 1.0), 0.55, 0.4)
    add_box("cantilever_canopy_0", (0, 0, 6.2), (18, 5.5, 1.0), mat_cantilever_canopy)
    mat_guard_house = make_mat("guard_house_mat", (0.8, 0.76, 0.7, 1.0), 0.05, 0.7)
    add_box("guard_house_0", (-9.5, 0, 1.8), (3.2, 3.2, 3.6), mat_guard_house)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT_DIR, "highlands_enterprise_gate.glb"), export_format="GLB")

if __name__ == "__main__":
    build_highlands_park_mall_pavilion()
    build_highlands_enterprise_gate()
