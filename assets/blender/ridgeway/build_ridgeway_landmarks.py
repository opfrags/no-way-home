"""Headless Blender (bpy) generator for MAP-06 — Ridgeway hero landmarks.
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

def build_ridgeway_north_estate_villa():
    clear_scene()
    mat_perimeter_wall = make_mat("perimeter_wall_mat", (0.86, 0.83, 0.77, 1.0), 0.05, 0.8)
    add_box("perimeter_wall_0", (0, 18, 1.3), (36, 0.5, 2.6), mat_perimeter_wall)
    add_box("perimeter_wall_1", (0, -18, 1.3), (36, 0.5, 2.6), mat_perimeter_wall)
    add_box("perimeter_wall_2", (-18, 0, 1.3), (0.5, 36, 2.6), mat_perimeter_wall)
    add_box("perimeter_wall_3", (18, 0, 1.3), (0.5, 36, 2.6), mat_perimeter_wall)
    mat_villa_main_block = make_mat("villa_main_block_mat", (0.9, 0.87, 0.81, 1.0), 0.05, 0.68)
    add_box("villa_main_block_0", (0, 2, 3.8), (22, 14, 7.6), mat_villa_main_block)
    add_box("villa_main_block_1", (-9, -7, 2.2), (7, 6, 4.4), mat_villa_main_block)
    mat_terracotta_hip_roof = make_mat("terracotta_hip_roof_mat", (0.58, 0.28, 0.2, 1.0), 0.1, 0.75)
    add_box("terracotta_hip_roof_0", (0, 2, 8.6), (24, 16, 2.2), mat_terracotta_hip_roof)
    add_box("terracotta_hip_roof_1", (-9, -7, 5.1), (8, 7, 1.4), mat_terracotta_hip_roof)
    mat_security_gate = make_mat("security_gate_mat", (0.16, 0.18, 0.2, 1.0), 0.7, 0.35)
    add_box("security_gate_0", (0, -18.2, 1.6), (6, 0.3, 3.2), mat_security_gate)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT_DIR, "ridgeway_north_estate_villa.glb"), export_format="GLB")

def build_ridgeway_corner_veranda():
    clear_scene()
    mat_veranda_wings = make_mat("veranda_wings_mat", (0.84, 0.78, 0.7, 1.0), 0.05, 0.72)
    add_box("veranda_wings_0", (-10, 0, 2.4), (8, 18, 4.8), mat_veranda_wings)
    add_box("veranda_wings_1", (10, 0, 2.4), (8, 18, 4.8), mat_veranda_wings)
    add_box("veranda_wings_2", (0, 7, 2.4), (14, 6, 4.8), mat_veranda_wings)
    mat_timber_pergola = make_mat("timber_pergola_mat", (0.42, 0.28, 0.16, 1.0), 0.05, 0.8)
    add_box("timber_pergola_0", (0, -2, 4.2), (14, 10, 0.5), mat_timber_pergola)
    mat_courtyard_paving = make_mat("courtyard_paving_mat", (0.62, 0.58, 0.52, 1.0), 0.05, 0.9)
    add_box("courtyard_paving_0", (0, -2, 0.15), (16, 14, 0.3), mat_courtyard_paving)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT_DIR, "ridgeway_corner_veranda.glb"), export_format="GLB")

if __name__ == "__main__":
    build_ridgeway_north_estate_villa()
    build_ridgeway_corner_veranda()
