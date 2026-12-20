#!/usr/bin/env python3
"""
No Way Home — Unreal Engine 5.4/5.5 Full-City 14-District Harare Map Assembler.
Reads NoWayHomeUE5/Content/Data/DT_HarareFullCityMap.json, imports all 14 Harare
district .glb meshes (LOC-01..LOC-14) plus HARARE-ROADS from
NoWayHomeUE5/Exports/Harare14Districts/ into /Game/Environment/Harare/Districts/,
places every district at its exact GPS-derived UE5 cm coordinate relative to
Samora Machel Ave x Julius Nyerere Way (0, 0, 0), and applies blue-hour lighting
+ wet asphalt puddles (05_harare_blue_hour_and_puddles.py).
"""
import json
from pathlib import Path
import unreal

PROJECT_DIR = Path(unreal.Paths.project_dir()).resolve()
MANIFEST_PATH = PROJECT_DIR / "Content" / "Data" / "DT_HarareFullCityMap.json"
EXPORTS_DIR = PROJECT_DIR / "Exports" / "Harare14Districts"
UE_DEST_ROOT = "/Game/Environment/Harare/Districts"


def import_glb(glb_path: Path, dest_folder: str):
    task = unreal.AssetImportTask()
    task.filename = str(glb_path)
    task.destination_path = dest_folder
    task.automated = True
    task.replace_existing = True
    task.save = True
    unreal.AssetToolsHelpers.get_asset_tools().import_asset_tasks([task])
    return task.imported_object_paths


def place_district_meshes(imported_paths, loc_cm, folder_label: str):
    actor_sub = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
    base_vec = unreal.Vector(float(loc_cm[0]), float(loc_cm[1]), float(loc_cm[2]))
    placed = 0
    for asset_path in imported_paths:
        asset = unreal.EditorAssetLibrary.load_asset(asset_path)
        if not isinstance(asset, unreal.StaticMesh):
            continue
        actor = actor_sub.spawn_actor_from_object(asset, base_vec, unreal.Rotator(0.0, 0.0, 0.0))
        if actor:
            actor.set_folder_path(f"Harare_14Districts/{folder_label}")
            placed += 1
    return placed


def main():
    if not MANIFEST_PATH.exists():
        raise FileNotFoundError(f"Missing manifest: {MANIFEST_PATH}")
    manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    total_placed = 0
    for entry in manifest["districts"]:
        did = entry["district_id"]
        slug = entry["name"]
        glb_file = EXPORTS_DIR / entry["glb_file"]
        if not glb_file.exists():
            unreal.log_warning(f"[SKIP] Missing GLB for {did}: {glb_file}")
            continue
        dest = f"{UE_DEST_ROOT}/{did}_{slug}"
        imported = import_glb(glb_file, dest)
        count = place_district_meshes(imported, entry["ue5_cm"], f"{did}_{slug}")
        total_placed += count
        unreal.log(f"[HARARE] {did} ({slug}): placed {count} static meshes at {entry['ue5_cm']} cm")

    blue_hour_script = PROJECT_DIR / "Tools" / "UE5Import" / "05_harare_blue_hour_and_puddles.py"
    if blue_hour_script.exists():
        exec(compile(blue_hour_script.read_text(encoding="utf-8"), str(blue_hour_script), "exec"), {"__name__": "__main__"})
    unreal.EditorLevelLibrary.save_current_level()
    unreal.log(f"[COMPLETE] Harare 14-District + Arterial Roads city assembled ({total_placed} static mesh actors).")


if __name__ == "__main__":
    main()
