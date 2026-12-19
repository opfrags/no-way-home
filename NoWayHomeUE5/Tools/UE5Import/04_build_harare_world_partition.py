#!/usr/bin/env python3
"""
No Way Home (UE 5.4 / 5.5) - Step 04: Harare Highveld Persistent Level Builder (v2 Clean Fix).

Builds a clean /Game/Maps/L_Harare_Persistent with:
1. Clean level rebuild (never duplicates actors when re-run).
2. 35 km x 35 km Harare Highveld ground terrain base at Z=0 (eliminates blue void).
3. Paved Harare CBD street grid & raised sidewalks centered at Samora Machel Ave x Julius Nyerere Way.
4. Crisp Harare Highveld (1,483 m altitude, 17.83 deg S) SkyAtmosphere, Sun, SkyLight,
   VolumetricCloud, subtle ExponentialHeightFog, and Lumen PostProcessVolume.
5. Automatic real-world scale normalization (fixes 100x meters-vs-cm FBX scale mismatches)
   and exact bounding-box grounding (Z = -bounds.min.z * scale_z) so zero buildings float
   or collide at (0, 0, 0).
6. ANWHHarareCrowdManager and PlayerStart at Samora Machel Ave x Julius Nyerere Way.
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

WORLD_MAT_FOLDER = "/Game/Materials/HarareWorld"

PROP_KEYWORDS = (
    "/props/",
    "traffic_robot",
    "market_stall",
    "weapon_locker",
    "roadblock_barrier",
    "street_lamp",
    "bench",
    "kiosk",
    "sign",
    "bin",
    "bollard",
    "booth",
)

STADIUM_KEYWORDS = ("stadium", "racecourse", "airport", "eastgate")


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


def _create_flat_pbr_material(
    mat_name: str,
    rgba: tuple[float, float, float, float],
    roughness: float,
    metallic: float = 0.0,
) -> unreal.Material | None:
    full_path = f"{WORLD_MAT_FOLDER}/{mat_name}"
    mel = unreal.MaterialEditingLibrary

    if unreal.EditorAssetLibrary.does_asset_exist(full_path):
        mat = unreal.EditorAssetLibrary.load_asset(full_path)
        if isinstance(mat, unreal.Material):
            mel.delete_all_material_expressions(mat)
    else:
        asset_tools = unreal.AssetToolsHelpers.get_asset_tools()
        mat = asset_tools.create_asset(mat_name, WORLD_MAT_FOLDER, unreal.Material, unreal.MaterialFactoryNew())

    if not isinstance(mat, unreal.Material):
        return None

    col = mel.create_material_expression(mat, unreal.MaterialExpressionConstant3Vector, -300, -120)
    col.set_editor_property("constant", unreal.LinearColor(*rgba))
    mel.connect_material_property(col, "", unreal.MaterialProperty.MP_BASE_COLOR)

    r_node = mel.create_material_expression(mat, unreal.MaterialExpressionConstant, -300, 40)
    r_node.set_editor_property("r", roughness)
    mel.connect_material_property(r_node, "", unreal.MaterialProperty.MP_ROUGHNESS)

    m_node = mel.create_material_expression(mat, unreal.MaterialExpressionConstant, -300, 140)
    m_node.set_editor_property("r", metallic)
    mel.connect_material_property(m_node, "", unreal.MaterialProperty.MP_METALLIC)

    mel.recompile_material(mat)
    unreal.EditorAssetLibrary.save_loaded_asset(mat, only_if_is_dirty=False)
    return mat


def create_harare_ground_and_cbd_roads() -> dict[str, int]:
    """Create a 35 km Harare Highveld ground plane and paved CBD avenue grid at Samora x Julius Nyerere."""
    actor_subsys = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
    plane_mesh = unreal.EditorAssetLibrary.load_asset("/Engine/BasicShapes/Plane")
    cube_mesh = unreal.EditorAssetLibrary.load_asset("/Engine/BasicShapes/Cube")

    if not isinstance(plane_mesh, unreal.StaticMesh) or not isinstance(cube_mesh, unreal.StaticMesh):
        _warn("BasicShapes/Plane or Cube not found; skipping terrain & road grid.")
        return {"ground": 0, "roads": 0, "sidewalks": 0}

    mat_earth = _create_flat_pbr_material("M_Harare_HighveldGround", (0.28, 0.25, 0.17, 1.0), roughness=0.92)
    mat_asphalt = _create_flat_pbr_material("M_Harare_CBDAsphalt", (0.065, 0.068, 0.072, 1.0), roughness=0.82)
    mat_sidewalk = _create_flat_pbr_material("M_Harare_CBDSidewalk", (0.36, 0.35, 0.33, 1.0), roughness=0.88)
    mat_marking = _create_flat_pbr_material("M_Harare_RoadMarking", (0.85, 0.80, 0.25, 1.0), roughness=0.65)

    # 1. 35 km x 35 km Harare Highveld Ground Plane (BasicShapes/Plane is 100cm x 100cm -> scale 35000 = 35 km)
    ground = actor_subsys.spawn_actor_from_object(
        plane_mesh,
        unreal.Vector(0.0, 0.0, 0.0),
        unreal.Rotator(0.0, 0.0, 0.0),
    )
    ground_count = 0
    if ground is not None:
        ground.set_actor_scale3d(unreal.Vector(35000.0, 35000.0, 1.0))
        ground.set_actor_label("Harare_Highveld_Terrain_35km")
        ground.set_folder_path("Harare/Terrain")
        smc = ground.get_component_by_class(unreal.StaticMeshComponent)
        if smc is not None and mat_earth is not None:
            smc.set_material(0, mat_earth)
        ground_count = 1

    # 2. Harare CBD Paved Road Grid (2.8 km x 2.4 km core around Samora Machel Ave x Julius Nyerere Way)
    # East-West Avenues (Y offsets in cm; 100 cm = 1 m)
    ew_avenues = [
        ("Samora_Machel_Ave", 0.0, 2600.0),         # Major 6-lane boulevard (26 m wide)
        ("Jason_Moyo_Ave", 24000.0, 1800.0),        # 240 m south
        ("Nelson_Mandela_Ave", 12000.0, 1800.0),    # 120 m south
        ("Robert_Mugabe_Rd", 36000.0, 2000.0),      # 360 m south
        ("Kenneth_Kaunda_Ave", 48000.0, 1800.0),    # 480 m south
        ("Herbert_Chitepo_Ave", -24000.0, 1800.0),  # 240 m north
        ("Josiah_Tongogara_Ave", -48000.0, 1800.0), # 480 m north
    ]
    # North-South Streets (X offsets in cm)
    ns_streets = [
        ("Julius_Nyerere_Way", 0.0, 2400.0),        # Major N-S arterial (24 m wide)
        ("First_Street_Mall", -18000.0, 1600.0),    # 180 m west
        ("Second_Street", 18000.0, 1800.0),         # 180 m east
        ("Third_Street", 36000.0, 1600.0),          # 360 m east
        ("Fourth_Street", 54000.0, 2000.0),         # 540 m east (Eastgate & 4th St Rank)
        ("Leopold_Takawira_St", -36000.0, 1800.0),  # 360 m west
        ("Chinhoyi_St", -54000.0, 1600.0),          # 540 m west
    ]

    road_count = 0
    sidewalk_count = 0
    road_len_cm = 280000.0  # 2.8 km span across CBD

    def _spawn_strip(
        label: str,
        cx: float,
        cy: float,
        cz: float,
        sx_cm: float,
        sy_cm: float,
        sz_cm: float,
        mat: unreal.Material | None,
        folder: str,
    ) -> bool:
        # BasicShapes/Cube is 100cm x 100cm x 100cm centered at origin
        act = actor_subsys.spawn_actor_from_object(
            cube_mesh,
            unreal.Vector(cx, cy, cz),
            unreal.Rotator(0.0, 0.0, 0.0),
        )
        if act is None:
            return False
        act.set_actor_scale3d(unreal.Vector(sx_cm / 100.0, sy_cm / 100.0, sz_cm / 100.0))
        act.set_actor_label(label)
        act.set_folder_path(folder)
        smc = act.get_component_by_class(unreal.StaticMeshComponent)
        if smc is not None and mat is not None:
            smc.set_material(0, mat)
        return True

    for name, y_cm, width_cm in ew_avenues:
        if _spawn_strip(f"Road_EW_{name}", 0.0, y_cm, 2.0, road_len_cm, width_cm, 4.0, mat_asphalt, "Harare/Roads"):
            road_count += 1
        # Center yellow divider line
        _spawn_strip(f"Line_EW_{name}", 0.0, y_cm, 4.5, road_len_cm, 28.0, 1.0, mat_marking, "Harare/Roads")
        # Raised sidewalks on north & south edges
        for side, sign in (("N", -1.0), ("S", 1.0)):
            sy_off = y_cm + sign * (width_cm * 0.5 + 220.0)
            if _spawn_strip(
                f"Sidewalk_EW_{name}_{side}", 0.0, sy_off, 8.0, road_len_cm, 400.0, 16.0, mat_sidewalk, "Harare/Sidewalks"
            ):
                sidewalk_count += 1

    for name, x_cm, width_cm in ns_streets:
        if _spawn_strip(f"Road_NS_{name}", x_cm, 0.0, 2.5, width_cm, road_len_cm, 4.0, mat_asphalt, "Harare/Roads"):
            road_count += 1
        _spawn_strip(f"Line_NS_{name}", x_cm, 0.0, 5.0, 28.0, road_len_cm, 1.0, mat_marking, "Harare/Roads")
        for side, sign in (("W", -1.0), ("E", 1.0)):
            sx_off = x_cm + sign * (width_cm * 0.5 + 220.0)
            if _spawn_strip(
                f"Sidewalk_NS_{name}_{side}", sx_off, 0.0, 8.0, 400.0, road_len_cm, 16.0, mat_sidewalk, "Harare/Sidewalks"
            ):
                sidewalk_count += 1

    _log(f"Created Harare Highveld ground ({ground_count}), CBD roads ({road_count}), sidewalks ({sidewalk_count}).")
    return {"ground": ground_count, "roads": road_count, "sidewalks": sidewalk_count}


def create_harare_lighting_and_lumen() -> list[str]:
    spawned: list[str] = []
    folder = "Harare/Lighting_Highveld"

    # 1. Harare Highveld Sun (1,483m altitude crisp warm sunlight)
    sun = _spawn_actor(
        unreal.DirectionalLight,
        unreal.Vector(0.0, 0.0, 2000.0),
        unreal.Rotator(pitch=-46.0, yaw=-135.0, roll=0.0),
        "Harare_Highveld_Sun",
        folder,
    )
    if sun is not None:
        comp = sun.get_component_by_class(unreal.DirectionalLightComponent)
        if comp is not None:
            comp.set_intensity(10.0)
            comp.set_light_color(unreal.LinearColor(1.0, 0.96, 0.89, 1.0))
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
            comp.set_editor_property("mie_scattering_scale", 0.0032)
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

    # 5. Subtle ExponentialHeightFog (crisp Highveld visibility — no grey washout)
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
            comp.set_editor_property("fog_density", 0.00045)
            comp.set_editor_property("enable_volumetric_fog", False)
            comp.set_editor_property("fog_inscattering_luminance", unreal.LinearColor(0.55, 0.68, 0.85, 1.0))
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
        settings.set_editor_property("auto_exposure_bias", 0.15)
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


def _compute_normalized_scale_and_ground_z(
    static_mesh: unreal.StaticMesh,
    asset_path: str,
    base_scale: tuple[float, float, float],
) -> tuple[tuple[float, float, float], float, bool]:
    """
    Inspect real imported StaticMesh bounds (in cm) and normalize meters-vs-cm explosions
    so props and buildings always match real-world Harare scale and sit flush on Z=0.
    """
    bbox = static_mesh.get_bounding_box()
    size_x = abs(float(bbox.max.x - bbox.min.x)) * base_scale[0]
    size_y = abs(float(bbox.max.y - bbox.min.y)) * base_scale[1]
    size_z = abs(float(bbox.max.z - bbox.min.z)) * base_scale[2]
    max_dim = max(size_x, size_y, size_z, 0.001)

    low_path = asset_path.lower()
    is_prop = any(kw in low_path for kw in PROP_KEYWORDS)
    is_stadium = any(kw in low_path for kw in STADIUM_KEYWORDS)
    is_eastgate_part = "eastgate_part_" in low_path

    factor = 1.0
    adjusted = False

    if not is_eastgate_part:
        if is_prop:
            # Props should be 1.5m - 5m (150 - 500 cm); catch 100x meter inflation or tiny cm export
            if max_dim > 1500.0:
                factor = 350.0 / max_dim
                adjusted = True
            elif max_dim < 40.0:
                factor = 250.0 / max_dim
                adjusted = True
        elif is_stadium:
            # Stadiums / large complexes: 40m - 280m (4,000 - 28,000 cm)
            if max_dim > 35000.0:
                factor = 18000.0 / max_dim
                adjusted = True
            elif max_dim < 500.0:
                factor = 12000.0 / max_dim
                adjusted = True
        else:
            # Standard Harare buildings/towers/pavilions: 8m - 130m (800 - 13,000 cm)
            if max_dim > 20000.0:
                factor = 4500.0 / max_dim
                adjusted = True
            elif max_dim < 180.0:
                factor = 2200.0 / max_dim
                adjusted = True

    sx = base_scale[0] * factor
    sy = base_scale[1] * factor
    sz = base_scale[2] * factor

    # Exact grounding: place mesh bottom (bbox.min.z * sz) flush at Z = 0 cm
    ground_z_cm = -float(bbox.min.z) * sz
    return (sx, sy, sz), ground_z_cm, adjusted


def place_harare_landmarks() -> tuple[int, int, int]:
    records = _load_placement_records()
    if not records:
        return 0, 0, 0

    actor_subsys = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
    placed = 0
    missing_assets = 0
    scale_fixed = 0
    occupied_coords: dict[tuple[int, int], int] = {}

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
        else:
            x_cm = float(rec.get("PosX_cm", 0.0))
            y_cm = float(rec.get("PosY_cm", 0.0))

        # Guard against any duplicate non-assembly coordinates colliding at identical (x, y)
        is_assembly = "eastgate_part_" in asset_path.lower()
        coord_key = (int(round(x_cm / 500.0)), int(round(y_cm / 500.0)))
        if not is_assembly:
            dup_count = occupied_coords.get(coord_key, 0)
            if dup_count > 0:
                x_cm += dup_count * 6500.0  # Offset by 65 m east to avoid interpenetration
            occupied_coords[coord_key] = dup_count + 1

        rot_dict = rec.get("ue5_rotation_deg", {})
        pitch = float(rot_dict.get("pitch", 0.0)) if isinstance(rot_dict, dict) else 0.0
        yaw = float(rot_dict.get("yaw", 0.0)) if isinstance(rot_dict, dict) else 0.0
        roll = float(rot_dict.get("roll", 0.0)) if isinstance(rot_dict, dict) else 0.0

        scale_arr = rec.get("ue5_scale", [1.0, 1.0, 1.0])
        base_scale = (
            (float(scale_arr[0]), float(scale_arr[1]), float(scale_arr[2]))
            if len(scale_arr) == 3
            else (1.0, 1.0, 1.0)
        )

        (sx, sy, sz), ground_z_cm, adjusted = _compute_normalized_scale_and_ground_z(
            static_mesh, asset_path, base_scale
        )
        if adjusted:
            scale_fixed += 1

        actor = actor_subsys.spawn_actor_from_object(
            static_mesh,
            unreal.Vector(x_cm, y_cm, ground_z_cm),
            unreal.Rotator(pitch=pitch, yaw=yaw, roll=roll),
        )
        if actor is not None:
            actor.set_actor_scale3d(unreal.Vector(sx, sy, sz))
            label = str(rec.get("name") or rec.get("id") or f"Harare_Landmark_{idx:03d}")
            district = str(rec.get("district") or "HarareCBD").replace(" ", "_")
            actor.set_actor_label(label)
            actor.set_folder_path(f"Harare/Landmarks/{district}")
            placed += 1

    _log(
        f"Placed {placed} Harare landmarks/buildings ({scale_fixed} auto-normalized for real-world scale; "
        f"{missing_assets} meshes not yet imported)."
    )
    return placed, missing_assets, scale_fixed


def spawn_gameplay_actors() -> dict[str, bool]:
    results = {"player_start": False, "crowd_manager": False}

    # PlayerStart on Samora Machel Ave x Julius Nyerere Way (Z = 120 cm above road)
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
    _log("=== Starting Step 04 (v2 Clean Fix): Build Harare Persistent World ===")
    level_subsys = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem)

    # Always recreate L_Harare_Persistent cleanly so old piled-up actors are wiped out
    level_subsys.new_level(TARGET_MAP_PATH)
    _log(f"Created clean level: {TARGET_MAP_PATH}")

    terrain_stats = create_harare_ground_and_cbd_roads()
    lighting_actors = create_harare_lighting_and_lumen()
    placed, missing, scale_fixed = place_harare_landmarks()
    gameplay = spawn_gameplay_actors()

    saved = level_subsys.save_current_level()
    result = {
        "step": "04_build_harare_world_partition",
        "map_path": TARGET_MAP_PATH,
        "terrain_and_roads": terrain_stats,
        "lighting_actors": lighting_actors,
        "landmarks_placed": placed,
        "landmarks_scale_normalized": scale_fixed,
        "landmarks_missing_mesh": missing,
        "gameplay_actors": gameplay,
        "level_saved": bool(saved),
    }
    _log(f"=== Completed Step 04: {json.dumps(result)} ===")
    return result


if __name__ == "__main__":
    run()
