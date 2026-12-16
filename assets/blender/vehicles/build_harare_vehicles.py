"""Headless Blender (bpy) generator for Phase 2 Harare vehicles (SYS-01).
Run: blender --background --python build_harare_vehicles.py
"""
import os, bpy
OUT_DIR = os.path.dirname(os.path.abspath(__file__))

def build_and_export(name, parts):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for pname, boxes, rgba, met, rough in parts:
        m = bpy.data.materials.new(pname + "_mat")
        m.use_nodes = True
        bsdf = m.node_tree.nodes.get("Principled BSDF")
        if bsdf:
            bsdf.inputs["Base Color"].default_value = rgba
            bsdf.inputs["Metallic"].default_value = met
            bsdf.inputs["Roughness"].default_value = rough
        for i, (cx, cy, cz, sx, sy, sz) in enumerate(boxes):
            bpy.ops.mesh.primitive_cube_add(size=1.0, location=(cx, -cz, cy))
            o = bpy.context.active_object
            o.name = f"{pname}_{i}"
            o.scale = (sx, sz, sy)
            o.data.materials.append(m)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT_DIR, name), export_format="GLB")
