import argparse
import os
import sys
import bpy
import bmesh
from mathutils import Matrix

DEFAULT_OUT = "assets/models/avenues_loc02/avenues_walkup_block.glb"
W, D, H = 18.0, 12.0, 13.5
FLOOR_H = 3.1
PLINTH_H = 1.2


def parse_args():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    parser = argparse.ArgumentParser(description="Build Harare Avenues 1960s Walk-Up GLB")
    parser.add_argument("--out", default=DEFAULT_OUT, help="Output .glb path")
    return parser.parse_args(argv)


def clear_scene():
    for col in (bpy.data.objects, bpy.data.meshes, bpy.data.materials):
        for item in list(col):
            col.remove(item, do_unlink=True)


def set_input(node, names, val):
    for n in names:
        if n in node.inputs:
            node.inputs[n].default_value = val
            return


def make_stucco_mat():
    mat = bpy.data.materials.new("WeatheredCreamStucco")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    set_input(bsdf, ("Base Color",), (0.76, 0.71, 0.59, 1.0))
    set_input(bsdf, ("Roughness",), 0.86)
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 9.0
    noise.inputs["Detail"].default_value = 8.0
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.25
    ramp.color_ramp.elements[0].color = (0.64, 0.58, 0.47, 1.0)
    ramp.color_ramp.elements[1].position = 0.78
    ramp.color_ramp.elements[1].color = (0.84, 0.79, 0.67, 1.0)
    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.18
    nt.links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(noise.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def make_brick_mat():
    mat = bpy.data.materials.new("TerracottaFaceBrick")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    set_input(bsdf, ("Base Color",), (0.48, 0.20, 0.12, 1.0))
    set_input(bsdf, ("Roughness",), 0.82)
    brick = nt.nodes.new("ShaderNodeTexBrick")
    brick.inputs["Scale"].default_value = 6.5
    brick.inputs["Mortar Size"].default_value = 0.025
    brick.inputs["Color1"].default_value = (0.50, 0.20, 0.11, 1.0)
    brick.inputs["Color2"].default_value = (0.37, 0.15, 0.09, 1.0)
    brick.inputs["Mortar"].default_value = (0.58, 0.55, 0.49, 1.0)
    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.28
    nt.links.new(brick.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(brick.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def make_concrete_mat():
    mat = bpy.data.materials.new("AgedConcreteTrim")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    set_input(bsdf, ("Base Color",), (0.58, 0.56, 0.51, 1.0))
    set_input(bsdf, ("Roughness",), 0.90)
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 14.0
    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.15
    nt.links.new(noise.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def make_steel_mat():
    mat = bpy.data.materials.new("DarkSteelRailing")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    set_input(bsdf, ("Base Color",), (0.09, 0.10, 0.11, 1.0))
    set_input(bsdf, ("Metallic",), 0.85)
    set_input(bsdf, ("Roughness",), 0.38)
    return mat


def make_glass_mat():
    mat = bpy.data.materials.new("WindowGlass")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    set_input(bsdf, ("Base Color",), (0.14, 0.21, 0.24, 1.0))
    set_input(bsdf, ("Roughness",), 0.08)
    set_input(bsdf, ("IOR",), 1.50)
    set_input(bsdf, ("Transmission Weight", "Transmission"), 0.72)
    set_input(bsdf, ("Alpha",), 0.55)
    mat.blend_method = "BLEND" if hasattr(mat, "blend_method") else "OPAQUE"
    return mat


def add_box(bm, cx, cy, cz, sx, sy, sz, mat_idx):
    xf = Matrix.Translation((cx, cy, cz)) @ Matrix.Diagonal((sx, sy, sz, 1.0))
    res = bmesh.ops.create_cube(bm, size=1.0, matrix=xf)
    for v in res["verts"]:
        for f in v.link_faces:
            f.material_index = mat_idx


def build_walkup():
    mats = [make_stucco_mat(), make_brick_mat(), make_concrete_mat(), make_steel_mat(), make_glass_mat()]
    STUCCO, BRICK, CONC, STEEL, GLASS = 0, 1, 2, 3, 4
    bm = bmesh.new()

    # 1. Terracotta face-brick plinth (Z: 0.0 -> 1.2)
    add_box(bm, 0.0, 0.0, PLINTH_H * 0.5, W + 0.16, D + 0.16, PLINTH_H, BRICK)
    # Recessed ground entry portico on front (+Y maps to -Z in Godot)
    add_box(bm, 0.0, D * 0.5 + 0.35, 2.85, 4.2, 1.1, 0.22, CONC)
    for px in (-1.9, 1.9):
        add_box(bm, px, D * 0.5 + 0.75, 1.45, 0.24, 0.24, 2.7, CONC)

    # 2. Main 4-story carcass (Z: 1.2 -> 12.8), recessed front zone for balconies
    carcass_h = 12.8 - PLINTH_H
    add_box(bm, 0.0, -0.7, PLINTH_H + carcass_h * 0.5, W, D - 1.4, carcass_h, STUCCO)
    # Ground floor full-depth front wall under upper balconies
    add_box(bm, 0.0, D * 0.5 - 0.7, PLINTH_H + (FLOOR_H - PLINTH_H) * 0.5, W, 1.4, FLOOR_H - PLINTH_H, STUCCO)

    # 3. Horizontal concrete floor slab bands & recessed front balconies (3 upper floors x 4 bays = 12)
    bay_centers = (-6.5, -2.2, 2.2, 6.5)
    for fl in range(1, 4):
        z0 = fl * FLOOR_H
        add_box(bm, 0.0, 0.0, z0, W + 0.14, D + 0.14, 0.22, CONC)
        # Balcony divider piers along front (+Y)
        for px in (-8.85, -4.35, 0.0, 4.35, 8.85):
            add_box(bm, px, D * 0.5 - 0.7, z0 + FLOOR_H * 0.5, 0.30, 1.4, FLOOR_H, STUCCO)
        # Railings + balcony doors per bay
        for bx in bay_centers:
            ry = D * 0.5 - 0.08
            add_box(bm, bx, ry, z0 + 1.02, 4.0, 0.05, 0.05, STEEL)
            add_box(bm, bx, ry, z0 + 0.16, 4.0, 0.04, 0.04, STEEL)
            for k in range(13):
                px = bx - 1.85 + k * (3.7 / 12.0)
                add_box(bm, px, ry, z0 + 0.59, 0.025, 0.025, 0.86, STEEL)
            # Recessed louvered balcony window & glass
            wy = D * 0.5 - 1.42
            add_box(bm, bx, wy, z0 + 1.55, 2.4, 0.10, 2.1, GLASS)
            add_box(bm, bx, wy + 0.05, z0 + 2.62, 2.5, 0.14, 0.08, STEEL)
            add_box(bm, bx, wy + 0.05, z0 + 0.48, 2.5, 0.14, 0.08, STEEL)
            for lv in range(5):
                add_box(bm, bx + 0.75, wy + 0.06, z0 + 0.85 + lv * 0.32, 0.85, 0.06, 0.03, STEEL)

    # 4. Side & rear louvered windows
    for fl in range(4):
        wz = fl * FLOOR_H + 1.65
        for side_x in (-W * 0.5 - 0.02, W * 0.5 + 0.02):
            for wy in (-3.2, 1.8):
                add_box(bm, side_x, wy, wz, 0.08, 1.9, 1.35, GLASS)
                add_box(bm, side_x, wy, wz + 0.70, 0.14, 2.0, 0.07, CONC)
                add_box(bm, side_x, wy, wz - 0.70, 0.14, 2.0, 0.09, CONC)
                for lv in range(4):
                    add_box(bm, side_x, wy, wz - 0.45 + lv * 0.30, 0.12, 1.85, 0.025, STEEL)
        for rx in (-6.2, -3.4, 3.4, 6.2):
            ry = -D * 0.5 - 0.02
            add_box(bm, rx, ry, wz, 1.8, 0.08, 1.35, GLASS)
            add_box(bm, rx, ry, wz + 0.70, 1.9, 0.14, 0.07, CONC)
            add_box(bm, rx, ry, wz - 0.70, 1.9, 0.14, 0.09, CONC)

    # 5. External breeze-block stairwell core on rear (-Y maps to +Z in Godot)
    core_y = -D * 0.5 - 1.4
    core_h = 14.2
    for sx in (-1.65, 1.65):
        add_box(bm, sx, core_y, core_h * 0.5, 0.30, 3.0, core_h, CONC)
    add_box(bm, 0.0, core_y, core_h - 0.18, 3.6, 3.2, 0.36, CONC)
    # Perforated breeze-block grille slats on rear face
    for gz in range(3, 27):
        add_box(bm, 0.0, core_y - 1.45, gz * 0.50, 3.0, 0.18, 0.16, CONC)
    for gx in (-1.0, 0.0, 1.0):
        add_box(bm, gx, core_y - 1.45, core_h * 0.5, 0.14, 0.18, core_h - 1.2, CONC)

    # 6. Rooftop slab & perimeter parapet (Z: 12.8 -> 13.5)
    add_box(bm, 0.0, 0.0, 12.8, W + 0.16, D + 0.16, 0.24, CONC)
    parapet_h = H - 12.8
    pz = 12.8 + parapet_h * 0.5
    add_box(bm, 0.0, D * 0.5 - 0.15, pz, W, 0.30, parapet_h, STUCCO)
    add_box(bm, 0.0, -D * 0.5 + 0.15, pz, W, 0.30, parapet_h, STUCCO)
    add_box(bm, -W * 0.5 + 0.15, 0.0, pz, 0.30, D - 0.6, parapet_h, STUCCO)
    add_box(bm, W * 0.5 - 0.15, 0.0, pz, 0.30, D - 0.6, parapet_h, STUCCO)

    mesh = bpy.data.meshes.new("AvenuesWalkupBlockMesh")
    bm.to_mesh(mesh)
    bm.free()
    for m in mats:
        mesh.materials.append(m)
    obj = bpy.data.objects.new("AvenuesWalkupBlock", mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def main():
    args = parse_args()
    out_path = os.path.abspath(args.out)
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    clear_scene()
    build_walkup()
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
    )
    print(f"Exported: {out_path}")


if __name__ == "__main__":
    main()
