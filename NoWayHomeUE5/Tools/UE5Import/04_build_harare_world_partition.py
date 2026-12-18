#!/usr/bin/env python3
"""
No Way Home (UE 5.4 / 5.5) - Step 04: Harare Highveld World Partition Level Builder.

Builds /Game/Maps/L_Harare_Persistent with:
- Harare Highveld (1,483 m altitude, 17.83 deg S) Lighting & Atmosphere Rig:
  DirectionalLight, SkyAtmosphere, SkyLight, VolumetricCloud, ExponentialHeightFog,
  and Unbound PostProcessVolume configured for Lumen GI + Lumen Reflections.
- Landmarks & CBD placement from ue5_harare_world_placement_manifest.json
  (including Joina City, Harare CBD, and 19 suburbs) with exact ue5_location_cm,
  ue5_ground_z_offset_cm, ue5_rotation_deg, and ue5_scale.
- ANWHHarareCrowdManager actor and PlayerStart at Samora Machel Ave x Julius Nyerere Way.
"""

from __future__ import annotations

import json
from pathlib import Path
from typing import Any

import unreal

CONTENT_DIR = Path(unreal.Paths.project_content_dir()).resolve()
TARGET_MAP_PATH = "/Game/Maps/L_Harare_Persistent"
PLACEMENT_CANDIDATES = [
    CONTENT_DIR / "Environment" / "Harare" / "ue5_harare_world_placement_manifest.json",
    CONTENT_DIR / "Data" / "ue5_harare_world_placement_manifest.json",
    CONTENT_DIR / "Data" / "DT_HarareLandmarks.json",
]


def _log(msg: str) -> None:
    unreal.log(f"[NWH-04-HarareWorld] {msg}")


def _warn(msg: str) -> None:
    unreal.log_warning(f"[NWH-04-HarareWorld] {msg}")


def _spawn_actor(
    actor_class: Any,
    location: unreal.Vector,
    rotation: unreal.Rotator,
    label: str,
    folder: str,
) -> unreal.Actor | None:
    actor_subsys = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
    actor = actor_subsys.spawn_actor_from_class(actor_class, location, rotation)
    if actor is not None:
        actor.set_actor_label(label)
        actor.set_folder_path(folder)
    return actor


def create_harare_lighting_and_lumen() -> list[str]:
    spawned: list[str] = []
    folder = "Harare/Lighting_Highveld"

    # 1. Harare Highveld Sun (1,483m altitude crisp warm sunlight)
    sun = _spawn_actor(
        unreal.DirectionalLight,
        unreal.Vector(0.0, 0.0, 2000.0),
        unreal.Rotator(pitch=-48.0, yaw=-135.0, roll=0.0),
        "Harare_Highveld_Sun",
        folder,
    )
    if sun is not None:
        comp = sun.get_component_by_class(unreal.DirectionalLightComponent)
        if comp is not None:
            comp.set_intensity(10.5)
            comp.set_light_color(unreal.LinearColor(1.0, 0.957, 0.878, 1.0))
            comp.set_editor_property("atmosphere_sun_light", True)
            comp.set_editor_property("use_temperature", True)
            comp.set_editor_property("temperature", 5850.0)
            comp.set_editor_property("mobility", unreal.ComponentMobility.MOVABLE)
        spawned.append("Harare_Highveld_Sun")

    # 2. SkyAtmosphere tuned for Harare Highveld altitude (1.483 km)
    sky_atmo = _spawn_actor(
        unreal.SkyAtmosphere,
        unreal.Vector(0.0, 0.0, 1800.0),
        unreal.Rotator(0.0, 0.0, 0.0),
        "Harare_SkyAtmosphere",
        folder,
    )
    if sky_atmo is not None:
        comp = sky_atmo.get_component_by_class(unreal.SkyAtmosphereComponent)
        if comp is not None:
            comp.set_editor_property("rayleigh_scattering_scale", 0.031)
            comp.set_editor_property("mie_scattering_scale", 0.0035)
        spawned.append("Harare_SkyAtmosphere")

    # 3. SkyLight with Real-Time Capture
    sky_light = _spawn_actor(
        unreal.SkyLight,
        unreal.Vector(0.0, 0.0, 1600.0),
        unreal.Rotator(0.0, 0.0, 0.0),
        "Harare_SkyLight",
        folder,
    )
    if sky_light is not None:
        comp = sky_light.get_component_by_class(unreal.SkyLightComponent)
        if comp is not None:
            comp.set_editor_property("real_time_capture", True)
            comp.set_editor_property("mobility", unreal.ComponentMobility.MOVABLE)
        spawned.append("Harare_SkyLight")

    # 4. VolumetricCloud
    clouds = _spawn_actor(
        unreal.VolumetricCloud,
        unreal.Vector(0.0, 0.0, 1400.0),
        unreal.Rotator(0.0, 0.0, 0.0),
        "Harare_VolumetricCloud",
        folder,
    )
    if clouds is not None:
        spawned.append("Harare_VolumetricCloud")

    # 5. ExponentialHeightFog
    fog = _spawn_actor(
        unreal.ExponentialHeightFog,
        unreal.Vector(0.0, 0.0, 1200.0),
        unreal.Rotator(0.0, 0.0, 0.0),
        "Harare_Highveld_Fog",
        folder,
    )
    if fog is not None:
        comp = fog.get_component_by_class(unreal.ExponentialHeightFogComponent)
        if comp is not None:
            comp.set_editor_property("fog_density", 0.006)
            comp.set_editor_property("enable_volumetric_fog", True)
            comp.set_editor_property("fog_inscattering_luminance", unreal.LinearColor(0.55, 0.65, 0.78, 1.0))
        spawned.append("Harare_Highveld_Fog")

    # 6. PostProcessVolume (Unbound, Lumen GI + Lumen Reflections)
    ppv = _spawn_actor(
        unreal.PostProcessVolume,
        unreal.Vector(0.0, 0.0, 1000.0),
        unreal.Rotator(0.0, 0.0, 0.0),
        "Harare_Lumen_PostProcess",
        folder,
    )
    if ppv is not None:
        ppv.set_editor_property("unbound", True)
        settings = ppv.get_editor_property("settings")
        settings.set_editor_property("override_dynamic_global_illumination_method", True)
        settings.set_editor_property(
            "dynamic_global_illumination_method", unreal.DynamicGlobalIlluminationMethod.LUMEN
        )
        settings.set_editor_property("override_reflection_method", True)
        settings.set_editor_property("reflection_method", unreal.ReflectionMethod.LUMEN)
        settings.set_editor_property("override_auto_exposure_bias", True)
        settings.set_editor_property("auto_exposure_bias", 0.25)
        ppv.set_editor_property("settings", settings)
        spawned.append("Harare_Lumen_PostProcess")

    _log(f"Spawned Harare Highveld lighting & Lumen rig: {', '.join(spawned)}")
    return spawned


def _load_placement_records() -> list[dict[str, Any]]:
    for path in PLACEMENT_CANDIDATES:
        if not path.exists():
            continue
        with path.open("r", encoding="utf-8") as fh:
            data = json.load(fh)
        if isinstance(data, dict) and "landmarks" in data:
            _log(f"Loaded {len(data['landmarks'])} landmarks from {path}")
            return data["landmarks"]
        if isinstance(data, list):
            _log(f"Loaded {len(data)} fallback landmark rows from {path}")
            return data
    _warn("No Harare placement manifest found.")
    return []


def place_harare_landmarks() -> tuple[int, int]:
    records = _load_placement_records()
    if not records:
        return 0, 0

    actor_subsys = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
    placed = 0
    missing_assets = 0

    for idx, rec in enumerate(records):
        asset_path = rec.get("ue5_asset_path") or rec.get("MeshAsset") or ""
        if not asset_path:
            continue

        if not unreal.EditorAssetLibrary.does_asset_exist(asset_path):
            missing_assets += 1
            continue

        static_mesh = unreal.EditorAssetLibrary.load_asset(asset_path)
        if not isinstance(static_mesh, unreal.StaticMesh):
            missing_assets += 1
            continue

        loc_dict = rec.get("ue5_location_cm", {})
        if isinstance(loc_dict, dict) and "x_cm" in loc_dict:
            x_cm = float(loc_dict.get("x_cm", 0.0))
            y_cm = float(loc_dict.get("y_cm", 0.0))
            z_cm = float(loc_dict.get("z_cm", 0.0)) + float(rec.get("ue5_ground_z_offset_cm", 0.0))
        else:
            x_cm = float(rec.get("PosX_cm", 0.0))
            y_cm = float(rec.get("PosY_cm", 0.0))
            z_cm = float(rec.get("PosZ_cm", 0.0))

        rot_dict = rec.get("ue5_rotation_deg", {})
        pitch = float(rot_dict.get("pitch", 0.0)) if isinstance(rot_dict, dict) else 0.0
        yaw = float(rot_dict.get("yaw", 0.0)) if isinstance(rot_dict, dict) else 0.0
        roll = float(rot_dict.get("roll", 0.0)) if isinstance(rot_dict, dict) else 0.0

        scale_arr = rec.get("ue5_scale", [1.0, 1.0, 1.0])
        sx, sy, sz = (float(scale_arr[0]), float(scale_arr[1]), float(scale_arr[2])) if len(scale_arr) == 3 else (1.0, 1.0, 1.0)

        actor = actor_subsys.spawn_actor_from_object(
            static_mesh,
            unreal.Vector(x_cm, y_cm, z_cm),
            unreal.Rotator(pitch=pitch, yaw=yaw, roll=roll),
        )
        if actor is not None:
            actor.set_actor_scale3d(unreal.Vector(sx, sy, sz))
            label = str(rec.get("name") or rec.get("id") or f"Harare_Landmark_{idx:03d}")
            district = str(rec.get("district") or "HarareCBD").replace(" ", "_")
            actor.set_actor_label(label)
            actor.set_folder_path(f"Harare/Landmarks/{district}")
            placed += 1

    _log(f"Placed {placed} Harare landmarks/buildings ({missing_assets} meshes not yet imported).")
    return placed, missing_assets


def spawn_gameplay_actors() -> dict[str, bool]:
    results = {"player_start": False, "crowd_manager": False}

    # PlayerStart at Samora Machel Ave x Julius Nyerere Way (Harare CBD origin)
    ps = _spawn_actor(
        unreal.PlayerStart,
        unreal.Vector(0.0, 0.0, 120.0),
        unreal.Rotator(0.0, 0.0, 0.0),
        "PlayerStart_Harare_CBD_Origin",
        "Harare/Gameplay",
    )
    results["player_start"] = ps is not None

    # ANWHHarareCrowdManager C++ actor
    crowd_cls = unreal.load_class(None, "/Script/NoWayHome.NWHHarareCrowdManager")
    if crowd_cls is not None:
        cm = _spawn_actor(
            crowd_cls,
            unreal.Vector(0.0, 0.0, 0.0),
            unreal.Rotator(0.0, 0.0, 0.0),
            "ANWHHarareCrowdManager_Harare",
            "Harare/Gameplay",
        )
        results["crowd_manager"] = cm is not None
        _log("Spawned ANWHHarareCrowdManager in L_Harare_Persistent.")
    else:
        _warn("C++ class /Script/NoWayHome.NWHHarareCrowdManager not loaded yet (compile C++ module first).")

    return results


def run() -> dict[str, Any]:
    _log("=== Starting Step 04: Build Harare Persistent World ===")
    level_subsys = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem)
    if unreal.EditorAssetLibrary.does_asset_exist(TARGET_MAP_PATH):
        level_subsys.load_level(TARGET_MAP_PATH)
        _log(f"Loaded existing level: {TARGET_MAP_PATH}")
    else:
        level_subsys.new_level(TARGET_MAP_PATH)
        _log(f"Created new level: {TARGET_MAP_PATH}")

    lighting_actors = create_harare_lighting_and_lumen()
    placed, missing = place_harare_landmarks()
    gameplay = spawn_gameplay_actors()

    saved = level_subsys.save_current_level()
    result = {
        "step": "04_build_harare_world_partition",
        "map_path": TARGET_MAP_PATH,
        "lighting_actors": lighting_actors,
        "landmarks_placed": placed,
        "landmarks_missing_mesh": missing,
        "gameplay_actors": gameplay,
        "level_saved": bool(saved),
    }
    _log(f"=== Completed Step 04: {json.dumps(result)} ===")
    return result


if __name__ == "__main__":
    run()
