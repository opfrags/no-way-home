"""
No Way Home — MAP-20 Blender Hero Landmark Generator (Chisipite & Glen Lorne District)
Usage (headless):
    blender --background --python assets/blender/chisipite_glen_lorne/build_chisipite_landmarks.py

Outputs (1 unit = 1 meter, +Y up on glTF export, PBR Principled BSDF materials):
    - assets/blender/chisipite_glen_lorne/chisipite_courtyard_pavilion.glb
    - assets/blender/chisipite_glen_lorne/glen_lorne_estate_gatehouse.glb
"""
import os
import bpy
import bmesh

OUT_DIR = os.path.dirname(os.path.abspath(__file__))


def clear_scene():
    """Reset to an empty scene before building each hero landmark."""
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, rgba, metallic=0.0, roughness=0.7):
    """Create a Principled BSDF PBR material compatible with Godot 4.3 glTF import."""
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


def add_hipped_roof(name, cx, cy, z_base, sx, sy, height, mat, ridge_ratio=0.52):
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


def add_pitched_roof(name, cx, cy, z_base, sx, sy, height, mat):
    """Create a gabled/pitched roof mesh along X in Blender Z-up space."""
    return add_hipped_roof(name, cx, cy, z_base, sx, sy, height, mat, ridge_ratio=1.0)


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


def build_chisipite_courtyard_pavilion():
    """Model the upscale Harare suburban shopping courtyard pavilion (4 PBR materials)."""
    clear_scene()
    m_terracotta = make_mat("TerracottaRoofTile", (0.68, 0.28, 0.16, 1.0), 0.05, 0.62)
    m_timber = make_mat("MsasaTimberPergola", (0.36, 0.21, 0.11, 1.0), 0.0, 0.74)
    m_planter = make_mat("ZimGranitePlanter", (0.46, 0.45, 0.42, 1.0), 0.05, 0.84)
    m_stucco = make_mat("CreamStuccoPillar", (0.88, 0.84, 0.76, 1.0), 0.0, 0.78)

    # Courtyard paving plinth (16 m x 11 m x 0.24 m)
    add_box((0.0, 0.0, 0.12), (16.0, 11.0, 0.24), m_planter, "CourtyardPlinth")

    # Six cream stucco perimeter columns + moulded capitals
    for x in (-6.8, 0.0, 6.8):
        for y in (-4.4, 4.4):
            add_box((x, y, 2.12), (0.56, 0.56, 3.76), m_stucco, "StuccoPillar")
            add_box((x, y, 4.08), (0.76, 0.76, 0.20), m_stucco, "PillarCapital")

    # Perimeter ring fascia beams
    for y in (-4.4, 4.4):
        add_box((0.0, y, 4.26), (14.4, 0.44, 0.32), m_stucco, "FasciaLong")
    for x in (-6.8, 6.8):
        add_box((x, 0.0, 4.26), (0.44, 9.2, 0.32), m_stucco, "FasciaShort")

    # Timber-accent pergola rafters & louvre beams
    for x in (-6.0, -4.5, -3.0, -1.5, 0.0, 1.5, 3.0, 4.5, 6.0):
        add_box((x, 0.0, 4.18), (0.18, 10.6, 0.24), m_timber, "PergolaRafter")
    for y in (-5.1, -3.6, 3.6, 5.1):
        add_box((0.0, y, 4.04), (15.6, 0.22, 0.20), m_timber, "PergolaLouvre")

    # Terracotta hipped roof + raised ridge cap
    add_hipped_roof("TerracottaHippedRoof", 0.0, 0.0, 4.42, 15.8, 10.4, 2.35, m_terracotta, 0.52)
    add_box((0.0, 0.0, 6.82), (8.2, 0.26, 0.18), m_terracotta, "RidgeCap")

    # Four corner stone planters + central seating planter
    for x in (-7.2, 7.2):
        for y in (-4.8, 4.8):
            add_box((x, y, 0.56), (1.45, 1.45, 0.68), m_planter, "CornerPlanter")
            add_box((x, y, 0.94), (1.55, 1.55, 0.08), m_timber, "PlanterTrim")
    add_box((0.0, 0.0, 0.48), (3.4, 1.8, 0.52), m_planter, "CenterPlanter")
    add_box((0.0, 0.0, 0.78), (3.6, 2.0, 0.08), m_timber, "CenterPlanterBench")

    export_glb("chisipite_courtyard_pavilion.glb")


def build_glen_lorne_estate_gatehouse():
    """Model the granite-clad ridge estate gatehouse with security boom arch (3 PBR materials)."""
    clear_scene()
    m_granite = make_mat("GlenLorneGraniteCladding", (0.42, 0.41, 0.39, 1.0), 0.04, 0.86)
    m_rooftile = make_mat("EstateCharcoalRoofTile", (0.18, 0.19, 0.21, 1.0), 0.10, 0.58)
    m_boom = make_mat("SecurityBoomSteel", (0.76, 0.18, 0.14, 1.0), 0.65, 0.35)

    # Guardhouse cabin + stepped granite plinth (left side)
    add_box((-4.2, 0.0, 1.75), (3.8, 4.2, 3.5), m_granite, "GuardhouseCabin")
    add_box((-4.2, 0.0, 0.20), (4.2, 4.6, 0.40), m_granite, "GuardhousePlinth")

    # Opposite granite pier + central carriageway bollard island
    add_box((4.6, 0.0, 2.15), (1.4, 1.8, 4.3), m_granite, "EastPier")
    add_box((4.6, 0.0, 0.20), (1.8, 2.2, 0.40), m_granite, "EastPierPlinth")
    add_box((0.4, 0.0, 0.65), (0.85, 2.4, 1.3), m_granite, "MedianIsland")

    # Overhead granite-clad portal arch beam
    add_box((0.2, 0.0, 4.35), (11.6, 1.9, 0.75), m_granite, "PortalArchBeam")

    # Pitched charcoal tile roof + ridge cap
    add_pitched_roof("GatehousePitchedRoof", 0.2, 0.0, 4.72, 12.6, 4.8, 1.85, m_rooftile)
    add_box((0.2, 0.0, 6.60), (12.6, 0.24, 0.16), m_rooftile, "GatehouseRidgeCap")

    # Entry & exit security boom pedestals, boom arms, and overhead signage frame
    add_box((-2.0, -0.6, 0.65), (0.42, 0.42, 1.10), m_boom, "EntryBoomBox")
    add_box((-0.8, -0.6, 1.05), (2.40, 0.10, 0.12), m_boom, "EntryBoomArm")
    add_box((3.5, 0.6, 0.65), (0.42, 0.42, 1.10), m_boom, "ExitBoomBox")
    add_box((2.1, 0.6, 1.05), (2.60, 0.10, 0.12), m_boom, "ExitBoomArm")
    add_box((0.2, 0.0, 3.88), (6.4, 0.18, 0.22), m_boom, "ArchSignageFrame")

    export_glb("glen_lorne_estate_gatehouse.glb")


if __name__ == "__main__":
    build_chisipite_courtyard_pavilion()
    build_glen_lorne_estate_gatehouse()
