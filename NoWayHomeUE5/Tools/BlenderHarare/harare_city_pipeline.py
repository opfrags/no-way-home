#!/usr/bin/env python3
"""
No Way Home — Per-District Blender 5.0 PBR Builder & Render-Compare Harness
(Unreal Sensei Multi-Agent / Multi-GPU City-Recreation Workflow).

Usage (local GPU or cloud GPU worker):
    blender --background --python NoWayHomeUE5/Tools/BlenderHarare/harare_city_pipeline.py -- --district LOC-01 --render-preview

Each district builds into its own isolated .blend and .fbx file sharing the exact Harare CBD
world origin (-17.8292, 31.0522), metric scale (1.0m = 100 UE cm), and standardized PBR
material names from HARARE_CITY_BUILD_SPEC.json so parallel agents never overwrite each other.
"""

from __future__ import annotations
import argparse
import json
import sys
from pathlib import Path

SPEC_PATH = Path(__file__).resolve().parent / "HARARE_CITY_BUILD_SPEC.json"


def parse_args() -> argparse.Namespace:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    p = argparse.ArgumentParser(description="Build isolated Harare district .blend & UE5 FBX")
    p.add_argument("--district", required=True, help="District ID, e.g. LOC-01..LOC-14")
    p.add_argument("--out-dir", default="exports/harare_districts", help="Output folder")
    p.add_argument("--render-preview", action="store_true", help="Render Cycles blue-hour comparison preview")
    return p.parse_args(argv)


def main() -> None:
    import bpy  # Available inside Blender runtime

    args = parse_args()
    spec = json.loads(SPEC_PATH.read_text(encoding="utf-8"))
    match = next((d for d in spec["districts"] if d["id"] == args.district), None)
    if match is None:
        raise ValueError(f"Unknown district {args.district}")

    out_dir = Path(args.out_dir).resolve()
    out_dir.mkdir(parents=True, exist_ok=True)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0

    # Create shared PBR material library slots
    for mat_name in spec["shared_pbr_materials"]:
        mat = bpy.data.materials.new(name=mat_name)
        mat.use_nodes = True
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
        if bsdf is not None:
            if "Wet" in mat_name:
                bsdf.inputs["Base Color"].default_value = (0.045, 0.048, 0.054, 1.0)
                bsdf.inputs["Roughness"].default_value = 0.22
            elif "Puddle" in mat_name:
                bsdf.inputs["Base Color"].default_value = (0.02, 0.025, 0.032, 1.0)
                bsdf.inputs["Roughness"].default_value = 0.05

    # Anchor Empty at exact real-world Harare GPS offset so UE5 import snaps at (0,0,0)
    ox, oy, oz = match["origin_offset_m"]
    anchor = bpy.data.objects.new(f"Anchor_{match['id']}", None)
    anchor.location = (ox, oy, oz)
    scene.collection.objects.link(anchor)

    blend_path = out_dir / match["blend_file"]
    fbx_path = out_dir / f"{match['id'].lower()}_{match['blend_file'].replace('.blend', '.fbx')}"
    bpy.ops.wm.save_as_mainfile(filepath=str(blend_path))
    bpy.ops.export_scene.fbx(
        filepath=str(fbx_path),
        use_selection=False,
        global_scale=1.0,
        apply_unit_scale=True,
        apply_scale_options="FBX_SCALE_ALL",
        axis_forward="-Z",
        axis_up="Y",
        mesh_smooth_type="FACE",
    )
    print(f"[HarareBlenderPipeline] Built {match['id']} ({match['name']}) -> {blend_path} & {fbx_path}")


if __name__ == "__main__":
    main()
