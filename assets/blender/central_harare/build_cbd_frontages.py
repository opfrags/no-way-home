"""Headless Blender (bpy) generator for MAP-03 — CBD Frontages & Africa Unity Square hero landmarks.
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

def build_first_street_mall_canopy():
    clear_scene()
    mat_arcade_pillars = make_mat("arcade_pillars_mat", (0.82, 0.76, 0.68, 1.0), 0.05, 0.75)
    add_box("arcade_pillars_0", (-16, 4, 2.5), (0.8, 0.8, 5), mat_arcade_pillars)
    add_box("arcade_pillars_1", (-8, 4, 2.5), (0.8, 0.8, 5), mat_arcade_pillars)
    add_box("arcade_pillars_2", (0, 4, 2.5), (0.8, 0.8, 5), mat_arcade_pillars)
    add_box("arcade_pillars_3", (8, 4, 2.5), (0.8, 0.8, 5), mat_arcade_pillars)
    add_box("arcade_pillars_4", (16, 4, 2.5), (0.8, 0.8, 5), mat_arcade_pillars)
    add_box("arcade_pillars_5", (-16, -4, 2.5), (0.8, 0.8, 5), mat_arcade_pillars)
    add_box("arcade_pillars_6", (-8, -4, 2.5), (0.8, 0.8, 5), mat_arcade_pillars)
    add_box("arcade_pillars_7", (0, -4, 2.5), (0.8, 0.8, 5), mat_arcade_pillars)
    add_box("arcade_pillars_8", (8, -4, 2.5), (0.8, 0.8, 5), mat_arcade_pillars)
    add_box("arcade_pillars_9", (16, -4, 2.5), (0.8, 0.8, 5), mat_arcade_pillars)
    mat_canopy_roof = make_mat("canopy_roof_mat", (0.2, 0.42, 0.34, 1.0), 0.35, 0.45)
    add_box("canopy_roof_0", (0, 0, 5.4), (36, 10, 0.7), mat_canopy_roof)
    add_box("canopy_roof_1", (0, 0, 6.2), (32, 6, 0.9), mat_canopy_roof)
    mat_kiosk_booths = make_mat("kiosk_booths_mat", (0.72, 0.45, 0.25, 1.0), 0.1, 0.65)
    add_box("kiosk_booths_0", (-10, 0, 1.4), (4, 3, 2.8), mat_kiosk_booths)
    add_box("kiosk_booths_1", (10, 0, 1.4), (4, 3, 2.8), mat_kiosk_booths)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT_DIR, "first_street_mall_canopy.glb"), export_format="GLB")

def build_africa_unity_square_fountain():
    clear_scene()
    mat_plaza_plinth = make_mat("plaza_plinth_mat", (0.74, 0.7, 0.64, 1.0), 0.05, 0.85)
    add_box("plaza_plinth_0", (0, 0, 0.4), (26, 26, 0.8), mat_plaza_plinth)
    add_box("plaza_plinth_1", (0, 0, 1.2), (14, 14, 0.8), mat_plaza_plinth)
    mat_fountain_basin = make_mat("fountain_basin_mat", (0.52, 0.56, 0.58, 1.0), 0.15, 0.45)
    add_box("fountain_basin_0", (0, 0, 2.0), (8, 8, 1.2), mat_fountain_basin)
    add_box("fountain_basin_1", (0, 0, 3.6), (2.2, 2.2, 3.2), mat_fountain_basin)
    add_box("fountain_basin_2", (0, 0, 4.4), (4.4, 4.4, 0.4), mat_fountain_basin)
    mat_water_surface = make_mat("water_surface_mat", (0.18, 0.52, 0.68, 0.9), 0.1, 0.12)
    add_box("water_surface_0", (0, 0, 2.55), (7.2, 7.2, 0.15), mat_water_surface)
    mat_jacaranda_pergola = make_mat("jacaranda_pergola_mat", (0.48, 0.34, 0.62, 1.0), 0.05, 0.7)
    add_box("jacaranda_pergola_0", (-10, 10, 2.4), (0.6, 0.6, 4.8), mat_jacaranda_pergola)
    add_box("jacaranda_pergola_1", (10, 10, 2.4), (0.6, 0.6, 4.8), mat_jacaranda_pergola)
    add_box("jacaranda_pergola_2", (-10, -10, 2.4), (0.6, 0.6, 4.8), mat_jacaranda_pergola)
    add_box("jacaranda_pergola_3", (10, -10, 2.4), (0.6, 0.6, 4.8), mat_jacaranda_pergola)
    add_box("jacaranda_pergola_4", (0, 10, 5.0), (21, 1.2, 0.4), mat_jacaranda_pergola)
    add_box("jacaranda_pergola_5", (0, -10, 5.0), (21, 1.2, 0.4), mat_jacaranda_pergola)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT_DIR, "africa_unity_square_fountain.glb"), export_format="GLB")

if __name__ == "__main__":
    build_first_street_mall_canopy()
    build_africa_unity_square_fountain()
