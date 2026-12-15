"""Headless Blender (bpy) generator for MAP-07 — Mbare & Mbare Musika hero landmarks.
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

def build_mbare_musika_market_shed():
    clear_scene()
    mat_market_concrete_pad = make_mat("market_concrete_pad_mat", (0.48, 0.45, 0.42, 1.0), 0.05, 0.92)
    add_box("market_concrete_pad_0", (0, 0, 0.25), (68, 34, 0.5), mat_market_concrete_pad)
    mat_corrugated_steel_roof = make_mat("corrugated_steel_roof_mat", (0.44, 0.48, 0.52, 1.0), 0.55, 0.48)
    add_box("corrugated_steel_roof_0", (0, 0, 6.4), (66, 30, 0.6), mat_corrugated_steel_roof)
    add_box("corrugated_steel_roof_1", (0, 0, 7.6), (64, 14, 1.4), mat_corrugated_steel_roof)
    mat_steel_columns = make_mat("steel_columns_mat", (0.28, 0.26, 0.24, 1.0), 0.6, 0.5)
    add_box("steel_columns_0", (-28, 12, 3.2), (0.6, 0.6, 6.4), mat_steel_columns)
    add_box("steel_columns_1", (-14, 12, 3.2), (0.6, 0.6, 6.4), mat_steel_columns)
    add_box("steel_columns_2", (0, 12, 3.2), (0.6, 0.6, 6.4), mat_steel_columns)
    add_box("steel_columns_3", (14, 12, 3.2), (0.6, 0.6, 6.4), mat_steel_columns)
    add_box("steel_columns_4", (28, 12, 3.2), (0.6, 0.6, 6.4), mat_steel_columns)
    add_box("steel_columns_5", (-28, -12, 3.2), (0.6, 0.6, 6.4), mat_steel_columns)
    add_box("steel_columns_6", (-14, -12, 3.2), (0.6, 0.6, 6.4), mat_steel_columns)
    add_box("steel_columns_7", (0, -12, 3.2), (0.6, 0.6, 6.4), mat_steel_columns)
    add_box("steel_columns_8", (14, -12, 3.2), (0.6, 0.6, 6.4), mat_steel_columns)
    add_box("steel_columns_9", (28, -12, 3.2), (0.6, 0.6, 6.4), mat_steel_columns)
    mat_vendor_stall_rows = make_mat("vendor_stall_rows_mat", (0.76, 0.48, 0.22, 1.0), 0.08, 0.78)
    add_box("vendor_stall_rows_0", (-18, 5, 1.3), (16, 3.5, 2.2), mat_vendor_stall_rows)
    add_box("vendor_stall_rows_1", (18, 5, 1.3), (16, 3.5, 2.2), mat_vendor_stall_rows)
    add_box("vendor_stall_rows_2", (-18, -5, 1.3), (16, 3.5, 2.2), mat_vendor_stall_rows)
    add_box("vendor_stall_rows_3", (18, -5, 1.3), (16, 3.5, 2.2), mat_vendor_stall_rows)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT_DIR, "mbare_musika_market_shed.glb"), export_format="GLB")

def build_rufaro_stadium_stand():
    clear_scene()
    mat_concrete_tier_stand = make_mat("concrete_tier_stand_mat", (0.64, 0.62, 0.58, 1.0), 0.05, 0.85)
    add_box("concrete_tier_stand_0", (0, -4, 2.0), (72, 14, 4), mat_concrete_tier_stand)
    add_box("concrete_tier_stand_1", (0, 0, 5.5), (72, 10, 5), mat_concrete_tier_stand)
    add_box("concrete_tier_stand_2", (0, 4, 9.5), (72, 8, 6), mat_concrete_tier_stand)
    mat_cantilever_roof = make_mat("cantilever_roof_mat", (0.18, 0.46, 0.28, 1.0), 0.45, 0.42)
    add_box("cantilever_roof_0", (0, 1, 15.2), (74, 18, 0.8), mat_cantilever_roof)
    mat_floodlight_pylons = make_mat("floodlight_pylons_mat", (0.72, 0.74, 0.76, 1.0), 0.6, 0.35)
    add_box("floodlight_pylons_0", (-34, 8, 16), (1.4, 1.4, 32), mat_floodlight_pylons)
    add_box("floodlight_pylons_1", (34, 8, 16), (1.4, 1.4, 32), mat_floodlight_pylons)
    add_box("floodlight_pylons_2", (-34, 6.5, 32.5), (5.5, 1.2, 2.4), mat_floodlight_pylons)
    add_box("floodlight_pylons_3", (34, 6.5, 32.5), (5.5, 1.2, 2.4), mat_floodlight_pylons)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT_DIR, "rufaro_stadium_stand.glb"), export_format="GLB")

if __name__ == "__main__":
    build_mbare_musika_market_shed()
    build_rufaro_stadium_stand()
