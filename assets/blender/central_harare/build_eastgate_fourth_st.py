"""Headless Blender (bpy) generator for MAP-04 — Eastgate Centre & Fourth Street Rank hero landmarks.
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

def build_eastgate_biomimetic_centre():
    clear_scene()
    mat_terracotta_blocks = make_mat("terracotta_blocks_mat", (0.72, 0.42, 0.3, 1.0), 0.08, 0.78)
    add_box("terracotta_blocks_0", (-18, 0, 16), (24, 42, 32), mat_terracotta_blocks)
    add_box("terracotta_blocks_1", (18, 0, 16), (24, 42, 32), mat_terracotta_blocks)
    mat_atrium_glass_roof = make_mat("atrium_glass_roof_mat", (0.22, 0.36, 0.44, 0.9), 0.45, 0.2)
    add_box("atrium_glass_roof_0", (0, 0, 24), (14, 40, 1.5), mat_atrium_glass_roof)
    add_box("atrium_glass_roof_1", (0, -20.5, 12), (14, 0.5, 24), mat_atrium_glass_roof)
    add_box("atrium_glass_roof_2", (0, 20.5, 12), (14, 0.5, 24), mat_atrium_glass_roof)
    mat_biomimetic_chimneys = make_mat("biomimetic_chimneys_mat", (0.62, 0.36, 0.26, 1.0), 0.1, 0.82)
    add_box("biomimetic_chimneys_0", (-20, 14, 35.5), (3.2, 3.2, 7), mat_biomimetic_chimneys)
    add_box("biomimetic_chimneys_1", (-20, 0, 35.5), (3.2, 3.2, 7), mat_biomimetic_chimneys)
    add_box("biomimetic_chimneys_2", (-20, -14, 35.5), (3.2, 3.2, 7), mat_biomimetic_chimneys)
    add_box("biomimetic_chimneys_3", (20, 14, 35.5), (3.2, 3.2, 7), mat_biomimetic_chimneys)
    add_box("biomimetic_chimneys_4", (20, 0, 35.5), (3.2, 3.2, 7), mat_biomimetic_chimneys)
    add_box("biomimetic_chimneys_5", (20, -14, 35.5), (3.2, 3.2, 7), mat_biomimetic_chimneys)
    mat_sunshade_fins = make_mat("sunshade_fins_mat", (0.55, 0.5, 0.46, 1.0), 0.2, 0.65)
    add_box("sunshade_fins_0", (-30.5, 0, 16), (1.0, 38, 28), mat_sunshade_fins)
    add_box("sunshade_fins_1", (30.5, 0, 16), (1.0, 38, 28), mat_sunshade_fins)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT_DIR, "eastgate_biomimetic_centre.glb"), export_format="GLB")

def build_fourth_street_kombi_rank():
    clear_scene()
    mat_rank_platform = make_mat("rank_platform_mat", (0.42, 0.42, 0.44, 1.0), 0.05, 0.9)
    add_box("rank_platform_0", (0, 0, 0.25), (48, 22, 0.5), mat_rank_platform)
    mat_steel_truss_canopy = make_mat("steel_truss_canopy_mat", (0.2, 0.32, 0.48, 1.0), 0.65, 0.38)
    add_box("steel_truss_canopy_0", (0, 0, 5.8), (46, 18, 0.6), mat_steel_truss_canopy)
    add_box("steel_truss_canopy_1", (-18, 7, 2.9), (0.6, 0.6, 5.8), mat_steel_truss_canopy)
    add_box("steel_truss_canopy_2", (0, 7, 2.9), (0.6, 0.6, 5.8), mat_steel_truss_canopy)
    add_box("steel_truss_canopy_3", (18, 7, 2.9), (0.6, 0.6, 5.8), mat_steel_truss_canopy)
    add_box("steel_truss_canopy_4", (-18, -7, 2.9), (0.6, 0.6, 5.8), mat_steel_truss_canopy)
    add_box("steel_truss_canopy_5", (0, -7, 2.9), (0.6, 0.6, 5.8), mat_steel_truss_canopy)
    add_box("steel_truss_canopy_6", (18, -7, 2.9), (0.6, 0.6, 5.8), mat_steel_truss_canopy)
    mat_dispatch_booth = make_mat("dispatch_booth_mat", (0.86, 0.66, 0.16, 1.0), 0.15, 0.55)
    add_box("dispatch_booth_0", (-20, 0, 1.8), (4.5, 4.5, 3.2), mat_dispatch_booth)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT_DIR, "fourth_street_kombi_rank.glb"), export_format="GLB")

if __name__ == "__main__":
    build_eastgate_biomimetic_centre()
    build_fourth_street_kombi_rank()
