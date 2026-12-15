"""Headless Blender (bpy) generator for MAP-08 — Westgate hero landmarks.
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

def build_westgate_mall_fountain_court():
    clear_scene()
    mat_arcade_wings = make_mat("arcade_wings_mat", (0.86, 0.78, 0.66, 1.0), 0.08, 0.68)
    add_box("arcade_wings_0", (-24, 0, 5.0), (18, 44, 10), mat_arcade_wings)
    add_box("arcade_wings_1", (24, 0, 5.0), (18, 44, 10), mat_arcade_wings)
    add_box("arcade_wings_2", (0, 18, 5.0), (36, 14, 10), mat_arcade_wings)
    mat_clock_gable_tower = make_mat("clock_gable_tower_mat", (0.76, 0.56, 0.38, 1.0), 0.12, 0.62)
    add_box("clock_gable_tower_0", (0, 18, 11.5), (10, 10, 13), mat_clock_gable_tower)
    add_box("clock_gable_tower_1", (0, 18, 19.5), (6, 6, 4), mat_clock_gable_tower)
    mat_terracotta_roofs = make_mat("terracotta_roofs_mat", (0.62, 0.3, 0.22, 1.0), 0.1, 0.74)
    add_box("terracotta_roofs_0", (-24, 0, 10.8), (20, 46, 2.0), mat_terracotta_roofs)
    add_box("terracotta_roofs_1", (24, 0, 10.8), (20, 46, 2.0), mat_terracotta_roofs)
    mat_fountain_court = make_mat("fountain_court_mat", (0.2, 0.54, 0.68, 0.9), 0.1, 0.15)
    add_box("fountain_court_0", (0, -6, 0.9), (10, 10, 1.4), mat_fountain_court)
    add_box("fountain_court_1", (0, -6, 1.65), (8.6, 8.6, 0.15), mat_fountain_court)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT_DIR, "westgate_mall_fountain_court.glb"), export_format="GLB")

def build_westgate_traffic_circle_monument():
    clear_scene()
    mat_roundabout_plinth = make_mat("roundabout_plinth_mat", (0.64, 0.6, 0.54, 1.0), 0.05, 0.85)
    add_box("roundabout_plinth_0", (0, 0, 0.7), (16, 16, 1.4), mat_roundabout_plinth)
    add_box("roundabout_plinth_1", (0, 0, 1.9), (9, 9, 1.0), mat_roundabout_plinth)
    mat_gateway_pylon = make_mat("gateway_pylon_mat", (0.22, 0.44, 0.32, 1.0), 0.4, 0.42)
    add_box("gateway_pylon_0", (0, 0, 7.5), (2.6, 2.6, 11), mat_gateway_pylon)
    add_box("gateway_pylon_1", (0, 0, 13.6), (4.4, 4.4, 1.4), mat_gateway_pylon)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT_DIR, "westgate_traffic_circle_monument.glb"), export_format="GLB")

if __name__ == "__main__":
    build_westgate_mall_fountain_court()
    build_westgate_traffic_circle_monument()
