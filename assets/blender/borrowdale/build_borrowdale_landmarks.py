"""Headless Blender (bpy) generator for MAP-09 — Borrowdale & Sam Levy's Village hero landmarks.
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

def build_sam_levys_clock_tower():
    clear_scene()
    mat_red_brick_arcade = make_mat("red_brick_arcade_mat", (0.64, 0.3, 0.22, 1.0), 0.08, 0.78)
    add_box("red_brick_arcade_0", (-16, 0, 4.0), (22, 14, 8), mat_red_brick_arcade)
    add_box("red_brick_arcade_1", (16, 0, 4.0), (22, 14, 8), mat_red_brick_arcade)
    mat_tudor_clock_tower = make_mat("tudor_clock_tower_mat", (0.68, 0.34, 0.24, 1.0), 0.1, 0.72)
    add_box("tudor_clock_tower_0", (0, 0, 9.5), (7.5, 7.5, 19), mat_tudor_clock_tower)
    add_box("tudor_clock_tower_1", (0, 0, 21.0), (5.2, 5.2, 4.5), mat_tudor_clock_tower)
    add_box("tudor_clock_tower_2", (0, 0, 24.5), (1.6, 1.6, 3.0), mat_tudor_clock_tower)
    mat_clock_faces = make_mat("clock_faces_mat", (0.94, 0.92, 0.86, 1.0), 0.1, 0.3)
    add_box("clock_faces_0", (0, -3.85, 15.5), (3.2, 0.2, 3.2), mat_clock_faces)
    add_box("clock_faces_1", (0, 3.85, 15.5), (3.2, 0.2, 3.2), mat_clock_faces)
    add_box("clock_faces_2", (3.85, 0, 15.5), (0.2, 3.2, 3.2), mat_clock_faces)
    add_box("clock_faces_3", (-3.85, 0, 15.5), (0.2, 3.2, 3.2), mat_clock_faces)
    mat_slate_roofs = make_mat("slate_roofs_mat", (0.24, 0.28, 0.32, 1.0), 0.25, 0.55)
    add_box("slate_roofs_0", (-16, 0, 9.0), (23, 15, 2.2), mat_slate_roofs)
    add_box("slate_roofs_1", (16, 0, 9.0), (23, 15, 2.2), mat_slate_roofs)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT_DIR, "sam_levys_clock_tower.glb"), export_format="GLB")

def build_borrowdale_racecourse_grandstand():
    clear_scene()
    mat_grandstand_tiers = make_mat("grandstand_tiers_mat", (0.86, 0.84, 0.78, 1.0), 0.08, 0.7)
    add_box("grandstand_tiers_0", (0, -2, 3.0), (58, 14, 6), mat_grandstand_tiers)
    add_box("grandstand_tiers_1", (0, 3, 8.0), (58, 10, 6), mat_grandstand_tiers)
    mat_canopy_roof = make_mat("canopy_roof_mat", (0.16, 0.42, 0.26, 1.0), 0.4, 0.45)
    add_box("canopy_roof_0", (0, 1, 13.4), (62, 18, 1.0), mat_canopy_roof)
    mat_stewards_box = make_mat("stewards_box_mat", (0.22, 0.34, 0.42, 0.9), 0.55, 0.2)
    add_box("stewards_box_0", (0, 5, 15.8), (14, 6, 3.8), mat_stewards_box)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT_DIR, "borrowdale_racecourse_grandstand.glb"), export_format="GLB")

if __name__ == "__main__":
    build_sam_levys_clock_tower()
    build_borrowdale_racecourse_grandstand()
