#!/usr/bin/env python3
"""
No Way Home (UE 5.4 / 5.5) - Step 02: Shared Humanoid Skeleton, Characters & Animations Importer.

1. Imports SKEL_NWH_Humanoid.fbx to establish the canonical shared USkeleton.
2. Batch imports all SK_*.fbx Skeletal Meshes across Content/Characters/
   (CoreCast, SideQuests, HarareNPCs, BaseBodies) bound to the shared skeleton
   with Morph Targets enabled.
3. Batch imports all A_*.fbx Animation Sequences across Content/Animations/
   bound to the shared skeleton at 30 fps.
"""

from __future__ import annotations

import json
from pathlib import Path
from typing import Any

import unreal

CONTENT_DIR = Path(unreal.Paths.project_content_dir()).resolve()
CHARACTERS_DIR = CONTENT_DIR / "Characters"
ANIMATIONS_DIR = CONTENT_DIR / "Animations"
SHARED_SKEL_FBX = ANIMATIONS_DIR / "SKEL_NWH_Humanoid.fbx"
SHARED_SKEL_DEST = "/Game/Animations"
SHARED_SKEL_MESH_NAME = "SKEL_NWH_Humanoid"


def _log(msg: str) -> None:
    unreal.log(f"[NWH-02-CharsAnims] {msg}")


def _warn(msg: str) -> None:
    unreal.log_warning(f"[NWH-02-CharsAnims] {msg}")


def import_shared_skeleton() -> unreal.Skeleton | None:
    if not SHARED_SKEL_FBX.exists():
        _warn(f"Canonical shared skeleton FBX not found: {SHARED_SKEL_FBX}")
        return None

    options = unreal.FbxImportUI()
    options.import_mesh = True
    options.import_as_skeletal = True
    options.import_animations = False
    options.import_materials = False
    options.import_textures = False
    options.create_physics_asset = True
    options.mesh_type_to_import = unreal.FBXImportType.FBXIT_SKELETAL_MESH
    options.skeletal_mesh_import_data.import_morph_targets = True
    options.skeletal_mesh_import_data.use_t0_as_ref_pose = True
    options.skeletal_mesh_import_data.convert_scene = True
    options.skeletal_mesh_import_data.force_front_x_axis = False

    task = unreal.AssetImportTask()
    task.filename = str(SHARED_SKEL_FBX)
    task.destination_path = SHARED_SKEL_DEST
    task.destination_name = SHARED_SKEL_MESH_NAME
    task.automated = True
    task.replace_existing = True
    task.save = True
    task.options = options

    unreal.AssetToolsHelpers.get_asset_tools().import_asset_tasks([task])

    candidate_paths = [
        f"{SHARED_SKEL_DEST}/{SHARED_SKEL_MESH_NAME}_Skeleton",
        f"{SHARED_SKEL_DEST}/{SHARED_SKEL_MESH_NAME}",
    ]
    for path in candidate_paths:
        asset = unreal.EditorAssetLibrary.load_asset(path)
        if isinstance(asset, unreal.Skeleton):
            _log(f"Loaded canonical shared Skeleton: {path}")
            return asset
        if isinstance(asset, unreal.SkeletalMesh):
            skel = asset.get_editor_property("skeleton")
            if isinstance(skel, unreal.Skeleton):
                _log(f"Resolved canonical shared Skeleton from mesh: {skel.get_path_name()}")
                return skel

    _warn("Could not resolve USkeleton from SKEL_NWH_Humanoid.fbx")
    return None


def import_skeletal_meshes(shared_skeleton: unreal.Skeleton | None) -> int:
    if not CHARACTERS_DIR.exists():
        _warn(f"Characters directory not found: {CHARACTERS_DIR}")
        return 0

    fbx_files = sorted(CHARACTERS_DIR.rglob("SK_*.fbx"))
    if not fbx_files:
        _warn(f"No SK_*.fbx files found under {CHARACTERS_DIR}")
        return 0

    tasks: list[unreal.AssetImportTask] = []
    for fbx_path in fbx_files:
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
        if shared_skeleton is not None:
            options.skeleton = shared_skeleton

        sm_data = options.skeletal_mesh_import_data
        sm_data.import_morph_targets = True
        sm_data.update_skeleton_reference_pose = False
        sm_data.use_t0_as_ref_pose = True
        sm_data.convert_scene = True
        sm_data.import_mesh_lo_ds = False

        task = unreal.AssetImportTask()
        task.filename = str(fbx_path)
        task.destination_path = dest_folder
        task.destination_name = fbx_path.stem
        task.automated = True
        task.replace_existing = True
        task.save = True
        task.options = options
        tasks.append(task)

    _log(f"Batch importing {len(tasks)} Skeletal Meshes with Morph Targets enabled...")
    unreal.AssetToolsHelpers.get_asset_tools().import_asset_tasks(tasks)

    imported = sum(1 for t in tasks if t.imported_object_paths)
    _log(f"Imported {imported}/{len(tasks)} character Skeletal Meshes.")
    return imported


def import_animations(shared_skeleton: unreal.Skeleton | None) -> int:
    if not ANIMATIONS_DIR.exists():
        _warn(f"Animations directory not found: {ANIMATIONS_DIR}")
        return 0

    if shared_skeleton is None:
        _warn("Shared skeleton is None; skipping A_*.fbx animation import to avoid unbound sequences.")
        return 0

    fbx_files = sorted(ANIMATIONS_DIR.rglob("A_*.fbx"))
    if not fbx_files:
        _warn(f"No A_*.fbx animation files found under {ANIMATIONS_DIR}")
        return 0

    tasks: list[unreal.AssetImportTask] = []
    for fbx_path in fbx_files:
        rel_dir = fbx_path.parent.relative_to(CONTENT_DIR).as_posix()
        dest_folder = f"/Game/{rel_dir}"

        options = unreal.FbxImportUI()
        options.import_mesh = False
        options.import_as_skeletal = False
        options.import_animations = True
        options.import_materials = False
        options.import_textures = False
        options.mesh_type_to_import = unreal.FBXImportType.FBXIT_ANIMATION
        options.skeleton = shared_skeleton

        anim_data = options.anim_sequence_import_data
        anim_data.animation_length = unreal.FBXAnimationLengthImportType.FBXALIT_EXPORTED_TIME
        anim_data.custom_sample_rate = 30
        anim_data.import_meshes_in_bone_hierarchy = False
        anim_data.remove_redundant_keys = True
        anim_data.convert_scene = True

        task = unreal.AssetImportTask()
        task.filename = str(fbx_path)
        task.destination_path = dest_folder
        task.destination_name = fbx_path.stem
        task.automated = True
        task.replace_existing = True
        task.save = True
        task.options = options
        tasks.append(task)

    _log(f"Batch importing {len(tasks)} Animation Sequences onto shared skeleton...")
    unreal.AssetToolsHelpers.get_asset_tools().import_asset_tasks(tasks)

    imported = sum(1 for t in tasks if t.imported_object_paths)
    _log(f"Imported {imported}/{len(tasks)} Animation Sequences.")
    return imported


def run() -> dict[str, Any]:
    _log("=== Starting Step 02: Characters & Animations ===")
    shared_skel = import_shared_skeleton()
    sk_count = import_skeletal_meshes(shared_skel)
    anim_count = import_animations(shared_skel)
    result = {
        "step": "02_import_characters_and_anims",
        "shared_skeleton": shared_skel.get_path_name() if shared_skel else None,
        "skeletal_meshes_imported": sk_count,
        "animations_imported": anim_count,
    }
    _log(f"=== Completed Step 02: {json.dumps(result)} ===")
    return result


if __name__ == "__main__":
    run()
