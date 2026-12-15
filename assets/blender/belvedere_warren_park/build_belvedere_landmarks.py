"""
No Way Home — MAP-15 Blender Hero Landmark Generator (Belvedere & Warren Park District)
Usage (headless):
    blender --background --python assets/blender/belvedere_warren_park/build_belvedere_landmarks.py

Outputs (1 unit = 1 meter, +Y up on glTF export, PBR Principled BSDF materials):
    - assets/blender/belvedere_warren_park/national_sports_stadium_bowl.glb
    - assets/blender/belvedere_warren_park/longcheng_plaza_arch.glb
"""
import math
import os
import bpy

OUT_DIR = os.path.dirname(os.path.abspath(__file__))


def clear_scene():
    """Reset Blender to an empty scene before building each hero landmark."""
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, rgba, metallic=0.0, roughness=0.7, emission=None, emission_strength=0.0):
    """Create a PBR Principled BSDF material for glTF 2.0 export."""
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission is not None and "Emission Color" in bsdf.inputs:
        bsdf.inputs["Emission Color"].default_value = emission
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def assign(obj, mat):
    """Attach a PBR material slot to the active mesh object."""
    obj.data.materials.append(mat)


def export_glb(filename):
    """Export the active scene to binary glTF 2.0 (.glb) with +Y up and applied transforms."""
    path = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
    )
    print(f"Exported {path}")


def build_national_sports_stadium_bowl():
    """Model Harare's National Sports Stadium: terraced elliptical bowl, canopy ribs, and 4 floodlight pylons."""
    clear_scene()
    m_conc = make_mat("StadiumConcrete", (0.76, 0.74, 0.70, 1.0), 0.0, 0.86)
    m_roof = make_mat("CanopyRoofSteel", (0.84, 0.86, 0.89, 1.0), 0.65, 0.35)
    m_turf = make_mat("PitchTurfGreen", (0.14, 0.44, 0.18, 1.0), 0.0, 0.92)
    m_pylon = make_mat(
        "FloodlightPylonMetal",
        (0.88, 0.90, 0.94, 1.0),
        0.78,
        0.28,
        emission=(0.18, 0.17, 0.14, 1.0),
        emission_strength=1.2,
    )

    # Central stadium pitch (Blender Z-up -> glTF +Y up on export)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, 0.15), scale=(74.0, 46.0, 0.3))
    assign(bpy.context.active_object, m_turf)

    # Three stepped elliptical concrete bowl tiers (approximated with scaled torus/cylinder rings)
    tiers = [
        (47.0, 33.5, 3.25, 6.5, 5.0),
        (56.0, 41.5, 9.5, 8.0, 5.0),
        (64.5, 49.0, 16.75, 8.5, 4.5),
    ]
    for rx, ry, z_mid, height, wall in tiers:
        bpy.ops.mesh.primitive_cylinder_add(vertices=36, radius=1.0, depth=height, location=(0.0, 0.0, z_mid))
        outer = bpy.context.active_object
        outer.scale = (rx + wall, ry + wall, 1.0)
        assign(outer, m_conc)

    # Canopy roof ribs over the East and West grandstands
    for side in (0.0, math.pi):
        for k in range(-3, 4):
            ang = side + k * 0.16
            x_mid = 58.0 * math.cos(ang)
            y_mid = 43.5 * math.sin(ang)
            bpy.ops.mesh.primitive_cube_add(
                size=1.0,
                location=(x_mid, y_mid, 23.2),
                rotation=(0.0, 0.0, ang),
                scale=(24.0, 1.2, 1.0),
            )
            assign(bpy.context.active_object, m_roof)

    # Four iconic corner floodlight pylons (38 m tall + angled lamp banks)
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            px, py = sx * 55.0, sy * 42.0
            bpy.ops.mesh.primitive_cone_add(
                vertices=8, radius1=1.4, radius2=0.75, depth=38.0, location=(px, py, 19.0)
            )
            assign(bpy.context.active_object, m_pylon)
            yaw = math.atan2(-py, -px)
            bpy.ops.mesh.primitive_cube_add(
                size=1.0,
                location=(px * 0.96, py * 0.96, 37.2),
                rotation=(0.0, 0.0, yaw),
                scale=(1.4, 6.8, 3.6),
            )
            assign(bpy.context.active_object, m_pylon)

    export_glb("national_sports_stadium_bowl.glb")


def build_longcheng_plaza_arch():
    """Model Longcheng Plaza's pagoda-inspired commercial gateway pavilion with red/gold trim."""
    clear_scene()
    m_red = make_mat("PagodaCrimsonRed", (0.72, 0.11, 0.10, 1.0), 0.10, 0.45)
    m_gold = make_mat("ImperialGoldTrim", (0.86, 0.68, 0.22, 1.0), 0.72, 0.28)
    m_stone = make_mat("GranitePlinthStone", (0.32, 0.33, 0.36, 1.0), 0.05, 0.84)

    # Four stone plinths and crimson pavilion columns
    for x in (-10.0, -5.5, 5.5, 10.0):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x, 0.0, 0.75), scale=(2.2, 2.4, 1.5))
        assign(bpy.context.active_object, m_stone)
        bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.52, depth=7.5, location=(x, 0.0, 5.25))
        assign(bpy.context.active_object, m_red)

    # Main crimson crossbeam and imperial gold lintel friezes
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, 8.8), scale=(23.0, 1.8, 1.3))
    assign(bpy.context.active_object, m_red)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, 9.6), scale=(12.5, 2.0, 1.1))
    assign(bpy.context.active_object, m_gold)
    for x in (-7.75, 7.75):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x, 0.0, 7.2), scale=(4.6, 1.2, 0.7))
        assign(bpy.context.active_object, m_gold)

    # Two-tier pagoda pavilion roofs + gold ridge finial
    bpy.ops.mesh.primitive_cone_add(
        vertices=4, radius1=14.5, radius2=8.0, depth=2.8, location=(0.0, 0.0, 11.2), rotation=(0.0, 0.0, math.pi / 4)
    )
    bpy.context.active_object.scale = (1.3, 0.35, 1.0)
    assign(bpy.context.active_object, m_stone)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, 13.4), scale=(11.0, 2.6, 1.8))
    assign(bpy.context.active_object, m_red)

    bpy.ops.mesh.primitive_cone_add(
        vertices=4, radius1=8.6, radius2=4.0, depth=2.4, location=(0.0, 0.0, 15.5), rotation=(0.0, 0.0, math.pi / 4)
    )
    bpy.context.active_object.scale = (1.3, 0.35, 1.0)
    assign(bpy.context.active_object, m_stone)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, 16.9), scale=(8.2, 0.65, 0.55))
    assign(bpy.context.active_object, m_gold)
    bpy.ops.mesh.primitive_cone_add(vertices=10, radius1=0.45, radius2=0.08, depth=1.6, location=(0.0, 0.0, 17.9))
    assign(bpy.context.active_object, m_gold)

    export_glb("longcheng_plaza_arch.glb")


if __name__ == "__main__":
    build_national_sports_stadium_bowl()
    build_longcheng_plaza_arch()
