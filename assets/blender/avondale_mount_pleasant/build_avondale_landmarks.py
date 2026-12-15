"""
No Way Home — MAP-26 Blender Hero Landmark Generator (Avondale & Mount Pleasant Upgrade for MAP-12)
Usage (headless):
    blender --background --python assets/blender/avondale_mount_pleasant/build_avondale_landmarks.py

Outputs (1 unit = 1 meter, +Y up on glTF export, PBR Principled BSDF materials):
    - assets/blender/avondale_mount_pleasant/avondale_clock_pavilion.glb (4 PBR materials)
    - assets/blender/avondale_mount_pleasant/uz_great_hall.glb (4 PBR materials)
"""
import os
import bpy
import bmesh

OUT_DIR = os.path.dirname(os.path.abspath(__file__))


def clear_scene():
    """Reset to an empty scene before building each hero landmark."""
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, rgba, metallic=0.0, roughness=0.7):
    """Create a Principled BSDF PBR material compatible with Godot 4.3 glTF 2.0 import."""
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    return mat


def assign(obj, mat):
    """Assign a PBR material to the active mesh object."""
    obj.data.materials.append(mat)


def add_box(loc, scale, mat, name="Box"):
    """Add a 1m-unit scaled box (Blender Z-up -> glTF +Y up on export)."""
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, scale=scale)
    obj = bpy.context.active_object
    obj.name = name
    assign(obj, mat)
    return obj


def add_cylinder(loc, radius, depth, mat, name="Cylinder", vertices=12):
    """Add a vertical cylinder in Blender Z-up space."""
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    assign(obj, mat)
    return obj


def add_hipped_roof(name, cx, cy, z_base, sx, sy, height, mat, ridge_ratio=0.5):
    """Create a 4-sided hipped roof mesh in Blender Z-up space."""
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    bm = bmesh.new()
    hx, hy = sx * 0.5, sy * 0.5
    rx = hx * ridge_ratio
    v0 = bm.verts.new((cx - hx, cy - hy, z_base))
    v1 = bm.verts.new((cx + hx, cy - hy, z_base))
    v2 = bm.verts.new((cx + hx, cy + hy, z_base))
    v3 = bm.verts.new((cx - hx, cy + hy, z_base))
    r0 = bm.verts.new((cx - rx, cy, z_base + height))
    r1 = bm.verts.new((cx + rx, cy, z_base + height))
    bm.faces.new((v0, v1, r1, r0))
    bm.faces.new((v2, v3, r0, r1))
    bm.faces.new((v3, v0, r0))
    bm.faces.new((v1, v2, r1))
    bm.faces.new((v3, v2, v1, v0))
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    assign(obj, mat)
    return obj


def add_pyramid_roof(name, cx, cy, z_base, sx, sy, height, mat):
    """Create a 4-sided pyramidal spire roof in Blender Z-up space."""
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    bm = bmesh.new()
    hx, hy = sx * 0.5, sy * 0.5
    v0 = bm.verts.new((cx - hx, cy - hy, z_base))
    v1 = bm.verts.new((cx + hx, cy - hy, z_base))
    v2 = bm.verts.new((cx + hx, cy + hy, z_base))
    v3 = bm.verts.new((cx - hx, cy + hy, z_base))
    apex = bm.verts.new((cx, cy, z_base + height))
    bm.faces.new((v0, v1, apex))
    bm.faces.new((v1, v2, apex))
    bm.faces.new((v2, v3, apex))
    bm.faces.new((v3, v0, apex))
    bm.faces.new((v3, v2, v1, v0))
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    assign(obj, mat)
    return obj


def export_glb(filename):
    """Export current scene as a binary glTF 2.0 (.glb) with +Y up."""
    out_path = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
    )
    print(f"Exported {out_path}")


def build_avondale_clock_pavilion():
    """Build Avondale Shopping Centre Clock Pavilion (4 PBR materials)."""
    clear_scene()
    m_stucco = make_mat("AvondaleStuccoCream", (0.92, 0.88, 0.79, 1.0), metallic=0.0, roughness=0.72)
    m_terra = make_mat("TerracottaTileRoof", (0.64, 0.25, 0.16, 1.0), metallic=0.0, roughness=0.68)
    m_bronze = make_mat("JacarandaBronzeTrim", (0.24, 0.19, 0.14, 1.0), metallic=0.75, roughness=0.35)
    m_dial = make_mat("ClockDialIvory", (0.96, 0.95, 0.90, 1.0), metallic=0.05, roughness=0.25)

    # Stepped plaza plinth
    add_box((0.0, 0.0, 0.225), (14.0, 14.0, 0.45), m_stucco, "PlazaPlinthBase")
    add_box((0.0, 0.0, 0.625), (12.2, 12.2, 0.35), m_stucco, "PlazaPlinthUpper")

    # 8 perimeter colonnade piers with bronze bases & capitals
    pier_coords = [
        (-5.4, -5.4), (0.0, -5.4), (5.4, -5.4), (5.4, 0.0),
        (5.4, 5.4), (0.0, 5.4), (-5.4, 5.4), (-5.4, 0.0),
    ]
    for i, (px, py) in enumerate(pier_coords):
        add_box((px, py, 2.9), (0.6, 0.6, 4.2), m_stucco, f"Pier_{i}")
        add_box((px, py, 0.95), (0.8, 0.8, 0.3), m_bronze, f"PierBase_{i}")
        add_box((px, py, 4.9), (0.78, 0.78, 0.24), m_bronze, f"PierCap_{i}")

    # Perimeter entablature & terracotta hipped canopy
    add_box((0.0, -5.4, 5.25), (11.6, 0.6, 0.5), m_stucco, "BeamSouth")
    add_box((0.0, 5.4, 5.25), (11.6, 0.6, 0.5), m_stucco, "BeamNorth")
    add_box((-5.4, 0.0, 5.25), (0.6, 11.6, 0.5), m_stucco, "BeamWest")
    add_box((5.4, 0.0, 5.25), (0.6, 11.6, 0.5), m_stucco, "BeamEast")
    add_hipped_roof("PavilionRoof", 0.0, 0.0, 5.5, 13.4, 13.4, 2.1, m_terra, ridge_ratio=0.15)

    # Central clock tower shaft, belfry, 4 clock faces, pyramidal spire & finial
    add_box((0.0, 0.0, 5.4), (3.4, 3.4, 9.2), m_stucco, "TowerShaft")
    add_box((0.0, 0.0, 10.1), (3.7, 3.7, 0.3), m_bronze, "TowerCorniceLower")
    add_box((0.0, 0.0, 11.8), (3.0, 3.0, 3.1), m_stucco, "TowerClockChamber")
    add_box((0.0, 0.0, 13.45), (3.4, 3.4, 0.28), m_bronze, "TowerCorniceUpper")

    for i, (dx, dy, sx, sy) in enumerate([
        (0.0, 1.53, 1.7, 0.08), (0.0, -1.53, 1.7, 0.08),
        (1.53, 0.0, 0.08, 1.7), (-1.53, 0.0, 0.08, 1.7),
    ]):
        add_box((dx, dy, 11.85), (sx + (0.18 if sx > 0.5 else 0.0), sy + (0.18 if sy > 0.5 else 0.0), 1.88), m_bronze, f"ClockBezel_{i}")
        add_box((dx * 1.02, dy * 1.02, 11.85), (sx, sy, 1.65), m_dial, f"ClockFace_{i}")

    add_pyramid_roof("TowerSpire", 0.0, 0.0, 13.6, 3.5, 3.5, 2.6, m_terra)
    add_cylinder((0.0, 0.0, 16.9), 0.08, 1.4, m_bronze, "SpireFinial", vertices=8)
    export_glb("avondale_clock_pavilion.glb")


def build_uz_great_hall():
    """Build University of Zimbabwe Great Hall colonnade & tiered roof (4 PBR materials)."""
    clear_scene()
    m_granite = make_mat("UZGranitePlinth", (0.45, 0.44, 0.42, 1.0), metallic=0.0, roughness=0.85)
    m_concrete = make_mat("UZBrutalistConcrete", (0.84, 0.81, 0.75, 1.0), metallic=0.0, roughness=0.78)
    m_copper = make_mat("UZCopperRoof", (0.26, 0.42, 0.36, 1.0), metallic=0.55, roughness=0.45)
    m_glass = make_mat("UZGlazingBronze", (0.14, 0.22, 0.28, 1.0), metallic=0.25, roughness=0.15)

    # Granite ceremonial podium and grand steps
    add_box((0.0, 0.0, 0.45), (34.0, 24.0, 0.9), m_granite, "GranitePodium")
    add_box((0.0, -12.9, 0.22), (22.0, 1.8, 0.44), m_granite, "GrandStepsMid")
    add_box((0.0, -14.3, 0.11), (22.0, 1.0, 0.22), m_granite, "GrandStepsLower")

    # Main auditorium mass and brutalist side fins
    add_box((0.0, 1.5, 5.15), (28.0, 17.5, 8.5), m_concrete, "AuditoriumCore")
    for side, sx in [("West", -14.2), ("East", 14.2)]:
        for i, fy in enumerate([8.5, 5.0, 1.5, -2.0, -5.5]):
            add_box((sx, fy, 5.15), (0.5, 0.7, 8.5), m_concrete, f"Fin_{side}_{i}")

    # Bronze foyer curtain wall behind front colonnade
    add_box((0.0, -7.4, 4.7), (24.0, 0.35, 7.6), m_glass, "FoyerCurtainWall")

    # 8-column ceremonial front colonnade & cantilevered portico entablature
    for i in range(8):
        cx = -12.25 + i * 3.5
        add_box((cx, -10.6, 4.7), (0.85, 0.85, 7.6), m_concrete, f"ColonnadeColumn_{i}")
        add_box((cx, -10.6, 1.05), (1.1, 1.1, 0.3), m_granite, f"ColumnBase_{i}")
    add_box((0.0, -9.2, 9.0), (30.0, 4.2, 1.1), m_concrete, "PorticoEntablature")

    # 3-tier copper-patina ceremonial roof with clerestory glazing band
    add_box((0.0, 0.8, 9.75), (31.6, 21.8, 0.65), m_copper, "RoofTierLower")
    add_box((0.0, 1.2, 10.9), (23.6, 14.6, 1.65), m_glass, "ClerestoryBand")
    add_box((0.0, 1.2, 12.0), (25.0, 16.0, 0.6), m_copper, "RoofTierMid")
    add_hipped_roof("RoofCrownCopper", 0.0, 1.2, 12.3, 24.6, 15.6, 2.4, m_copper, ridge_ratio=0.55)
    export_glb("uz_great_hall.glb")


if __name__ == "__main__":
    build_avondale_clock_pavilion()
    build_uz_great_hall()
