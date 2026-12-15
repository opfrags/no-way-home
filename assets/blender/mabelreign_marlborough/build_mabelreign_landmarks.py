"""
No Way Home — MAP-16 Blender Hero Landmark Generator (Mabelreign & Marlborough District)
Usage (headless):
    blender --background --python assets/blender/mabelreign_marlborough/build_mabelreign_landmarks.py

Outputs (1 unit = 1 meter, +Y up on glTF export, PBR Principled BSDF materials):
    - assets/blender/mabelreign_marlborough/stortford_parade_arcade.glb
    - assets/blender/mabelreign_marlborough/marlborough_water_tower.glb
"""
import math
import os
import bpy

OUT_DIR = os.path.dirname(os.path.abspath(__file__))


def clear_scene():
    """Reset Blender to an empty factory scene before building a landmark."""
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, rgba, metallic=0.0, roughness=0.75):
    """Create a Principled BSDF PBR material compatible with glTF 2.0 export."""
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    return mat


def assign(obj, mat):
    """Attach a PBR material to the active mesh object."""
    obj.data.materials.append(mat)


def export_glb(filename):
    """Export scene to binary glTF 2.0 (.glb) with +Y up and applied transforms."""
    path = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
    )
    print(f"Exported {path}")


def build_stortford_parade_arcade():
    """Model the classic 1950s Harare colonnaded shopping arcade at Stortford Parade.

    Includes 4 PBR materials: cream colonial plaster, terracotta pitched roof tiles,
    stone walkway colonnade pillars, and emerald-green 1950s signage fascia.
    Note: Blender uses Z-up; glTF exporter converts automatically to +Y up.
    """
    clear_scene()
    m_plaster = make_mat("ColonialPlasterCream", (0.88, 0.84, 0.75, 1.0), 0.0, 0.82)
    m_roof = make_mat("TerracottaRoofTile", (0.64, 0.26, 0.16, 1.0), 0.0, 0.72)
    m_stone = make_mat("ArcadePillarStone", (0.72, 0.70, 0.65, 1.0), 0.0, 0.86)
    m_fascia = make_mat("SignageFasciaGreen", (0.11, 0.36, 0.22, 1.0), 0.15, 0.42)

    # Main retail shopfront block (28m wide x 9m deep x 5.4m high)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 1.5, 2.7), scale=(28.0, 9.0, 5.4))
    assign(bpy.context.active_object, m_plaster)

    # Covered walkway concrete plinth
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, -4.5, 0.15), scale=(28.4, 3.2, 0.3))
    assign(bpy.context.active_object, m_stone)

    # Walkway soffit / colonnade lintel deck
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, -4.4, 4.15), scale=(28.4, 3.2, 0.4))
    assign(bpy.context.active_object, m_plaster)

    # Terracotta pitched roof over main block (prism built from 3-sided cylinder along X)
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=3,
        radius=5.8,
        depth=29.2,
        location=(0.0, 1.5, 6.7),
        rotation=(0.0, math.radians(90.0), 0.0),
    )
    roof_obj = bpy.context.active_object
    roof_obj.scale = (1.0, 0.9, 0.45)
    assign(roof_obj, m_roof)

    # Terracotta awning trim over covered walkway
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, -4.6, 4.55), scale=(28.8, 3.4, 0.45))
    assign(bpy.context.active_object, m_roof)

    # Classic 1950s signage fascia across the front colonnade
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, -6.08, 4.25), scale=(28.4, 0.22, 0.85))
    assign(bpy.context.active_object, m_fascia)

    # Six covered walkway colonnade pillars
    for px in (-12.5, -7.5, -2.5, 2.5, 7.5, 12.5):
        bpy.ops.mesh.primitive_cylinder_add(
            vertices=12,
            radius=0.26,
            depth=3.7,
            location=(px, -5.75, 2.15),
        )
        assign(bpy.context.active_object, m_stone)

    export_glb("stortford_parade_arcade.glb")


def build_marlborough_water_tower():
    """Model the elevated cylindrical concrete municipal water tower in Marlborough.

    Includes 3 PBR materials: weathered municipal concrete, braced steel grey,
    and ochre safety catwalk handrails.
    """
    clear_scene()
    m_conc = make_mat("MunicipalConcrete", (0.74, 0.73, 0.69, 1.0), 0.0, 0.88)
    m_steel = make_mat("BracedSteelGrey", (0.34, 0.37, 0.40, 1.0), 0.65, 0.45)
    m_rail = make_mat("CatwalkSafetyRail", (0.78, 0.56, 0.14, 1.0), 0.45, 0.38)

    # Concrete foundation plinth
    bpy.ops.mesh.primitive_cone_add(vertices=16, radius1=6.2, radius2=5.8, depth=1.2, location=(0.0, 0.0, 0.6))
    assign(bpy.context.active_object, m_conc)

    # Central steel riser shaft
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.85, depth=14.8, location=(0.0, 0.0, 8.6))
    assign(bpy.context.active_object, m_steel)

    # Elevated cylindrical concrete water tank
    bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=5.4, depth=7.2, location=(0.0, 0.0, 19.5))
    assign(bpy.context.active_object, m_conc)

    # Conical concrete roof cap
    bpy.ops.mesh.primitive_cone_add(vertices=24, radius1=5.6, radius2=0.8, depth=1.6, location=(0.0, 0.0, 23.9))
    assign(bpy.context.active_object, m_conc)

    # Perimeter steel catwalk ring at tank base
    bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=6.5, depth=0.35, location=(0.0, 0.0, 15.85))
    assign(bpy.context.active_object, m_steel)

    # Perimeter safety handrail ring
    bpy.ops.mesh.primitive_torus_add(
        major_radius=6.4,
        minor_radius=0.07,
        major_segments=24,
        minor_segments=8,
        location=(0.0, 0.0, 16.95),
    )
    assign(bpy.context.active_object, m_rail)

    # Six braced radial support columns + horizontal steel bracing + handrail posts
    col_r = 4.6
    for i in range(6):
        ang = 2.0 * math.pi * i / 6.0
        cx, cy = col_r * math.cos(ang), col_r * math.sin(ang)
        bpy.ops.mesh.primitive_cone_add(
            vertices=10,
            radius1=0.52,
            radius2=0.46,
            depth=14.8,
            location=(cx, cy, 8.5),
        )
        assign(bpy.context.active_object, m_conc)

        rx, ry = 6.35 * math.cos(ang), 6.35 * math.sin(ang)
        bpy.ops.mesh.primitive_cylinder_add(
            vertices=8,
            radius=0.08,
            depth=1.05,
            location=(rx, ry, 16.45),
        )
        assign(bpy.context.active_object, m_rail)

        ang_next = 2.0 * math.pi * ((i + 1) % 6) / 6.0
        mx = 0.5 * (cx + col_r * math.cos(ang_next))
        my = 0.5 * (cy + col_r * math.sin(ang_next))
        brace_yaw = math.atan2(col_r * math.sin(ang_next) - cy, col_r * math.cos(ang_next) - cx)
        for bz in (6.0, 11.0):
            bpy.ops.mesh.primitive_cube_add(
                size=1.0,
                location=(mx, my, bz),
                rotation=(0.0, 0.0, brace_yaw),
                scale=(4.6, 0.35, 0.35),
            )
            assign(bpy.context.active_object, m_steel)

    export_glb("marlborough_water_tower.glb")


if __name__ == "__main__":
    build_stortford_parade_arcade()
    build_marlborough_water_tower()
