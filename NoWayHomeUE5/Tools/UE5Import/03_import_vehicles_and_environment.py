#!/usr/bin/env python3
"""
No Way Home (UE 5.4 / 5.5) - Step 03: Chaos Vehicles, Nanite Harare Environment & Audio Importer.

1. Imports all Chaos Vehicle Skeletal Meshes (SK_VEH_*.fbx) from Content/Vehicles/
   with Physics Assets enabled for Chaos Wheeled Vehicle rigs.
2. Imports all Static Meshes (SM_*.fbx) across Content/Environment/Harare/
   (CentralHarare, JoinaCity, Landmarks/EastgateCentre, Districts LOC-07..LOC-10,
   Props, Streetscape, and 19 Suburbs) plus companion vehicle static meshes (SM_VEH_*.fbx)
   with Nanite explicitly enabled (nanite_settings.enabled = True).
3. Imports all Harare WAV soundscapes & UI SFX from Content/Audio/ into /Game/Audio.
"""

from __future__ import annotations

import json
from pathlib import Path
from typing import Any

import unreal

CONTENT_DIR = Path(unreal.Paths.project_content_dir()).resolve()
VEHICLES_DIR = CONTENT_DIR / "Vehicles"
ENV_HARARE_DIR = CONTENT_DIR / "Environment" / "Harare"
AUDIO_DIR = CONTENT_DIR / "Audio"


def _log(msg: str) -> None:
    unreal.log(f"[NWH-03-VehEnv] {msg}")


def _warn(msg: str) -> None:
    unreal.log_warning(f"[NWH-03-VehEnv] {msg}")


def _enable_nanite_on_static_mesh(mesh: unreal.StaticMesh) -> bool:
    try:
        nanite_settings = mesh.get_editor_property("nanite_settings")
        nanite_settings.enabled = True
        mesh.set_editor_property("nanite_settings", nanite_settings)

        sm_subsys = unreal.get_editor_subsystem(unreal.StaticMeshEditorSubsystem)
        if sm_subsys is not None and hasattr(sm_subsys, "set_nanite_settings"):
            sm_subsys.set_nanite_settings(mesh, nanite_settings, apply_changes=True)
        else:
            mesh.post_edit_change()

        unreal.EditorAssetLibrary.save_loaded_asset(mesh, only_if_is_dirty=False)
        return True
    except Exception as exc:
        _warn(f"Could not enable Nanite on {mesh.get_path_name()}: {exc}")
        return False


def import_chaos_vehicles() -> int:
    if not VEHICLES_DIR.exists():
        _warn(f"Vehicles directory not found: {VEHICLES_DIR}")
        return 0

    sk_files = sorted(VEHICLES_DIR.rglob("SK_VEH_*.fbx"))
    if not sk_files:
        _warn(f"No SK_VEH_*.fbx files found under {VEHICLES_DIR}")
        return 0

    tasks: list[unreal.AssetImportTask] = []
    for fbx_path in sk_files:
        rel_dir = fbx_path.parent.relative_to(CONTENT_DIR).as_posix()
        dest_folder = f"/Game/{rel_dir}"

        options = unreal.FbxImportUI()
        options.import_mesh = True
        options.import_as_skeletal = True
        options.import_animations = False
        options.import_materials = True
        options.import_textures = True
        options.create_physics_asset = True
        options.mesh_type_to_import = unreal.FBXImportType.FBXIT_SKELETAL_MESH

        sm_data = options.skeletal_mesh_import_data
        sm_data.use_t0_as_ref_pose = True
        sm_data.convert_scene = True
        sm_data.force_front_x_axis = True

        task = unreal.AssetImportTask()
        task.filename = str(fbx_path)
        task.destination_path = dest_folder
        task.destination_name = fbx_path.stem
        task.automated = True
        task.replace_existing = True
        task.save = True
        task.options = options
        tasks.append(task)

    _log(f"Batch importing {len(tasks)} Chaos Vehicle Skeletal Meshes...")
    unreal.AssetToolsHelpers.get_asset_tools().import_asset_tasks(tasks)

    imported = sum(1 for t in tasks if t.imported_object_paths)
    _log(f"Imported {imported}/{len(tasks)} Chaos Vehicle Skeletal Meshes.")
    return imported


def import_nanite_static_meshes() -> tuple[int, int]:
    fbx_files: list[Path] = []
    if ENV_HARARE_DIR.exists():
        fbx_files.extend(sorted(ENV_HARARE_DIR.rglob("SM_*.fbx")))
    if VEHICLES_DIR.exists():
        fbx_files.extend(sorted(VEHICLES_DIR.rglob("SM_VEH_*.fbx")))

    if not fbx_files:
        _warn("No SM_*.fbx static meshes found in Environment/Harare or Vehicles.")
        return 0, 0

    tasks: list[unreal.AssetImportTask] = []
    expected_paths: list[str] = []

    for fbx_path in fbx_files:
        rel_dir = fbx_path.parent.relative_to(CONTENT_DIR).as_posix()
        dest_folder = f"/Game/{rel_dir}"
        dest_name = fbx_path.stem

        options = unreal.FbxImportUI()
        options.import_mesh = True
        options.import_as_skeletal = False
        options.import_animations = False
        options.import_materials = True
        options.import_textures = True
        options.mesh_type_to_import = unreal.FBXImportType.FBXIT_STATIC_MESH

        static_data = options.static_mesh_import_data
        static_data.combine_meshes = True
        static_data.auto_generate_collision = True
        static_data.build_nanite = True
        static_data.generate_lightmap_u_vs = True
        static_data.convert_scene = True

        task = unreal.AssetImportTask()
        task.filename = str(fbx_path)
        task.destination_path = dest_folder
        task.destination_name = dest_name
        task.automated = True
        task.replace_existing = True
        task.save = False
        task.options = options
        tasks.append(task)
        expected_paths.append(f"{dest_folder}/{dest_name}")

    _log(f"Batch importing {len(tasks)} Nanite Static Meshes (Harare landmarks, Eastgate, LOC-07..10, Joina City, props, 19 suburbs)...")
    unreal.AssetToolsHelpers.get_asset_tools().import_asset_tasks(tasks)

    imported_count = 0
    nanite_enabled_count = 0
    for asset_path in expected_paths:
        mesh = unreal.EditorAssetLibrary.load_asset(asset_path)
        if isinstance(mesh, unreal.StaticMesh):
            imported_count += 1
            if _enable_nanite_on_static_mesh(mesh):
                nanite_enabled_count += 1

    _log(f"Imported {imported_count}/{len(tasks)} Static Meshes; Nanite enabled on {nanite_enabled_count}.")
    return imported_count, nanite_enabled_count


def import_harare_audio() -> int:
    """Import all recovered Harare WAV soundscapes & UI SFX into /Game/Audio."""
    if not AUDIO_DIR.exists():
        _warn(f"Audio directory not found: {AUDIO_DIR}")
        return 0

    wav_files = sorted(AUDIO_DIR.glob("*.wav"))
    if not wav_files:
        return 0

    tasks: list[unreal.AssetImportTask] = []
    for wav_path in wav_files:
        task = unreal.AssetImportTask()
        task.filename = str(wav_path)
        task.destination_path = "/Game/Audio"
        task.destination_name = wav_path.stem
        task.replace_existing = True
        task.automated = True
        task.save = True
        tasks.append(task)

    unreal.AssetToolsHelpers.get_asset_tools().import_asset_tasks(tasks)
    imported = sum(1 for t in tasks if t.imported_object_paths)
    _log(f"Imported {imported}/{len(tasks)} Harare WAV audio files into /Game/Audio.")
    return imported


def run() -> dict[str, Any]:
    _log("=== Starting Step 03: Chaos Vehicles, Nanite Environment & Audio ===")
    veh_count = import_chaos_vehicles()
    sm_count, nanite_count = import_nanite_static_meshes()
    audio_count = import_harare_audio()
    result = {
        "step": "03_import_vehicles_and_environment",
        "chaos_vehicles_imported": veh_count,
        "static_meshes_imported": sm_count,
        "nanite_enabled_meshes": nanite_count,
        "audio_wavs_imported": audio_count,
    }
    _log(f"=== Completed Step 03: {json.dumps(result)} ===")
    return result


if __name__ == "__main__":
    run()
