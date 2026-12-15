"""Headless Blender (bpy) generator for MAP-02 — Central Harare CBD Landmarks hero landmarks.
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

def build_rbz_tower():
    clear_scene()
    mat_podium_granite = make_mat("podium_granite_mat", (0.62, 0.56, 0.5, 1.0), 0.1, 0.65)
    add_box("podium_granite_0", (0, 0, 4.5), (46, 36, 9), mat_podium_granite)
    add_box("podium_granite_1", (0, 0, 10), (38, 28, 2), mat_podium_granite)
    mat_tower_shaft_granite = make_mat("tower_shaft_granite_mat", (0.68, 0.61, 0.54, 1.0), 0.12, 0.58)
    add_box("tower_shaft_granite_0", (0, 0, 46), (28, 22, 72), mat_tower_shaft_granite)
    add_box("tower_shaft_granite_1", (0, 0, 90), (22, 18, 16), mat_tower_shaft_granite)
    add_box("tower_shaft_granite_2", (0, 0, 103), (16, 14, 10), mat_tower_shaft_granite)
    mat_glass_curtain_bands = make_mat("glass_curtain_bands_mat", (0.14, 0.24, 0.34, 1.0), 0.65, 0.18)
    add_box("glass_curtain_bands_0", (0, -11.2, 28), (24, 0.4, 54), mat_glass_curtain_bands)
    add_box("glass_curtain_bands_1", (0, 11.2, 28), (24, 0.4, 54), mat_glass_curtain_bands)
    add_box("glass_curtain_bands_2", (14.2, 0, 28), (0.4, 18, 54), mat_glass_curtain_bands)
    add_box("glass_curtain_bands_3", (-14.2, 0, 28), (0.4, 18, 54), mat_glass_curtain_bands)
    mat_crown_spire = make_mat("crown_spire_mat", (0.78, 0.72, 0.62, 1.0), 0.4, 0.35)
    add_box("crown_spire_0", (0, 0, 112), (10, 10, 8), mat_crown_spire)
    add_box("crown_spire_1", (0, 0, 119), (1.2, 1.2, 8), mat_crown_spire)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT_DIR, "rbz_tower.glb"), export_format="GLB")

def build_joina_city_tower():
    clear_scene()
    mat_mall_podium = make_mat("mall_podium_mat", (0.76, 0.66, 0.52, 1.0), 0.1, 0.6)
    add_box("mall_podium_0", (0, 0, 7), (56, 48, 14), mat_mall_podium)
    add_box("mall_podium_1", (0, 0, 15.5), (50, 42, 3), mat_mall_podium)
    mat_bronze_office_tower = make_mat("bronze_office_tower_mat", (0.58, 0.44, 0.28, 1.0), 0.5, 0.3)
    add_box("bronze_office_tower_0", (0, 4, 48), (34, 24, 64), mat_bronze_office_tower)
    add_box("bronze_office_tower_1", (0, -9, 48), (24, 6, 62), mat_bronze_office_tower)
    mat_curtain_glazing = make_mat("curtain_glazing_mat", (0.18, 0.22, 0.26, 1.0), 0.7, 0.15)
    add_box("curtain_glazing_0", (0, -12.2, 48), (22, 0.4, 58), mat_curtain_glazing)
    add_box("curtain_glazing_1", (0, 16.2, 48), (30, 0.4, 58), mat_curtain_glazing)
    add_box("curtain_glazing_2", (17.2, 4, 48), (0.4, 20, 58), mat_curtain_glazing)
    add_box("curtain_glazing_3", (-17.2, 4, 48), (0.4, 20, 58), mat_curtain_glazing)
    mat_rooftop_crown = make_mat("rooftop_crown_mat", (0.7, 0.56, 0.36, 1.0), 0.45, 0.35)
    add_box("rooftop_crown_0", (0, 4, 83), (28, 18, 6), mat_rooftop_crown)
    add_box("rooftop_crown_1", (0, 4, 88), (18, 12, 4), mat_rooftop_crown)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT_DIR, "joina_city_tower.glb"), export_format="GLB")

if __name__ == "__main__":
    build_rbz_tower()
    build_joina_city_tower()
