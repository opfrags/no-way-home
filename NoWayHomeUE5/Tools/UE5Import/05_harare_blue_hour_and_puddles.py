#!/usr/bin/env python3
"""
No Way Home (UE 5.4 / 5.5) — Step 05: Harare Blue-Hour Lighting, Wet Reflective Asphalt,
Rain Puddles & Emissive Fake Harare LED Billboards (Unreal Sensei City-Recreation Workflow).

Run via UnrealEditor-Cmd or UE5 Python console after 04_build_harare_world_partition.py:
    UnrealEditor-Cmd.exe NoWayHome.uproject -run=pythonscript \
        -script="Tools/UE5Import/05_harare_blue_hour_and_puddles.py" -unattended -nop4 -nosplash -NullRHI
"""

from __future__ import annotations
import unreal

WORLD_MAT_FOLDER = "/Game/Materials/HarareWorld"
TARGET_MAP_PATH = "/Game/Maps/L_Harare_Persistent"

FAKE_HARARE_BILLBOARDS = [
    ("Billboard_JoinaTechHub", (-1200.0, 1450.0, 1650.0), (0.0, 0.0, 180.0), (1.0, 0.72, 0.15), 18.0),
    ("Billboard_HarareStatic5G", (1650.0, -1450.0, 1850.0), (0.0, 0.0, 0.0), (0.15, 0.78, 1.0), 20.0),
    ("Billboard_Ama2KFestLive", (-18200.0, 1350.0, 1500.0), (0.0, 0.0, 90.0), (0.88, 0.20, 0.95), 22.0),
    ("Billboard_HighveldExpress", (18200.0, -1350.0, 1600.0), (0.0, 0.0, -90.0), (1.0, 0.35, 0.18), 16.0),
    ("Billboard_ZambeziGoldEx", (3500.0, 12200.0, 1750.0), (0.0, 0.0, 180.0), (1.0, 0.84, 0.28), 19.0),
    ("Billboard_MbareFreshMkt", (-3500.0, 24200.0, 1400.0), (0.0, 0.0, 0.0), (0.20, 0.92, 0.45), 15.0),
]


def _make_pbr_mat(name: str, color: tuple[float, float, float, float], roughness: float, metallic: float = 0.0, emissive_boost: float = 0.0):
    asset_path = f"{WORLD_MAT_FOLDER}/{name}"
    if unreal.EditorAssetLibrary.does_asset_exist(asset_path):
        mat = unreal.EditorAssetLibrary.load_asset(asset_path)
    else:
        tools = unreal.AssetToolsHelpers.get_asset_tools()
        mat = tools.create_asset(name, WORLD_MAT_FOLDER, unreal.Material, unreal.MaterialFactoryNew())
    if not isinstance(mat, unreal.Material):
        return None
    me = unreal.MaterialEditingLibrary
    me.delete_all_material_expressions(mat)

    c_node = me.create_material_expression(mat, unreal.MaterialExpressionConstant4Vector, -360, -120)
    c_node.set_editor_property("constant", unreal.LinearColor(*color))
    me.connect_material_property(c_node, "", unreal.MaterialProperty.MP_BASE_COLOR)

    r_node = me.create_material_expression(mat, unreal.MaterialExpressionConstant, -360, 60)
    r_node.set_editor_property("r", roughness)
    me.connect_material_property(r_node, "", unreal.MaterialProperty.MP_ROUGHNESS)

    m_node = me.create_material_expression(mat, unreal.MaterialExpressionConstant, -360, 160)
    m_node.set_editor_property("r", metallic)
    me.connect_material_property(m_node, "", unreal.MaterialProperty.MP_METALLIC)

    if emissive_boost > 0.0:
        e_node = me.create_material_expression(mat, unreal.MaterialExpressionConstant4Vector, -360, 280)
        e_node.set_editor_property(
            "constant",
            unreal.LinearColor(color[0] * emissive_boost, color[1] * emissive_boost, color[2] * emissive_boost, 1.0),
        )
        me.connect_material_property(e_node, "", unreal.MaterialProperty.MP_EMISSIVE_COLOR)

    me.recompile_material(mat)
    unreal.EditorAssetLibrary.save_asset(asset_path)
    return mat


def apply_blue_hour_lighting() -> None:
    actor_subsys = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
    for actor in actor_subsys.get_all_level_actors():
        lbl = actor.get_actor_label()
        if lbl == "Harare_Highveld_Sun":
            actor.set_actor_rotation(unreal.Rotator(pitch=-6.5, yaw=-135.0, roll=0.0), False)
            comp = actor.get_component_by_class(unreal.DirectionalLightComponent)
            if comp is not None:
                comp.set_intensity(1.8)
                comp.set_editor_property("use_temperature", True)
                comp.set_editor_property("temperature", 3400.0)
        elif lbl == "Harare_SkyAtmosphere":
            comp = actor.get_component_by_class(unreal.SkyAtmosphereComponent)
            if comp is not None:
                comp.set_editor_property("rayleigh_scattering_scale", 0.048)
                comp.set_editor_property("mie_scattering_scale", 0.0085)


def upgrade_wet_asphalt_and_spawn_puddles() -> int:
    actor_subsys = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
    plane_mesh = unreal.EditorAssetLibrary.load_asset("/Engine/BasicShapes/Plane")
    wet_asphalt = _make_pbr_mat("M_Harare_CBDAsphalt_Wet", (0.045, 0.048, 0.054, 1.0), roughness=0.22, metallic=0.04)
    puddle_mat = _make_pbr_mat("M_Harare_RainPuddle", (0.02, 0.025, 0.032, 1.0), roughness=0.05, metallic=0.12)

    for actor in actor_subsys.get_all_level_actors():
        if actor.get_actor_label().startswith("Road_"):
            smc = actor.get_component_by_class(unreal.StaticMeshComponent)
            if smc is not None and wet_asphalt is not None:
                smc.set_material(0, wet_asphalt)

    puddle_coords = [
        (-850.0, 220.0, 5.4, 9.5, 5.2),
        (920.0, -340.0, 5.4, 11.0, 6.0),
        (-18000.0, 480.0, 5.4, 8.5, 4.8),
        (18000.0, -600.0, 5.4, 10.2, 5.5),
        (450.0, 12000.0, 5.4, 9.0, 4.5),
        (-620.0, 24000.0, 5.4, 10.5, 5.0),
        (2400.0, -180.0, 5.4, 8.0, 4.2),
        (-4200.0, 310.0, 5.4, 12.0, 6.2),
    ]
    spawned = 0
    if isinstance(plane_mesh, unreal.StaticMesh) and puddle_mat is not None:
        for idx, (x, y, z, sx, sy) in enumerate(puddle_coords, 1):
            p = actor_subsys.spawn_actor_from_object(plane_mesh, unreal.Vector(x, y, z), unreal.Rotator(0.0, idx * 17.0, 0.0))
            if p is not None:
                p.set_actor_scale3d(unreal.Vector(sx, sy, 1.0))
                p.set_actor_label(f"Harare_CBD_Puddle_{idx:02d}")
                p.set_folder_path("Harare/Puddles_WetReflections")
                smc = p.get_component_by_class(unreal.StaticMeshComponent)
                if smc is not None:
                    smc.set_material(0, puddle_mat)
                spawned += 1
    return spawned


def spawn_fake_harare_billboards_and_streetlamps() -> int:
    actor_subsys = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
    cube_mesh = unreal.EditorAssetLibrary.load_asset("/Engine/BasicShapes/Cube")
    count = 0
    if isinstance(cube_mesh, unreal.StaticMesh):
        for label, loc, rot, rgb, boost in FAKE_HARARE_BILLBOARDS:
            mat = _make_pbr_mat(f"M_{label}", (rgb[0], rgb[1], rgb[2], 1.0), roughness=0.18, metallic=0.1, emissive_boost=boost)
            act = actor_subsys.spawn_actor_from_object(cube_mesh, unreal.Vector(*loc), unreal.Rotator(*rot))
            if act is not None:
                act.set_actor_scale3d(unreal.Vector(9.0, 0.35, 4.2))
                act.set_actor_label(label)
                act.set_folder_path("Harare/Emissive_Billboards")
                smc = act.get_component_by_class(unreal.StaticMeshComponent)
                if smc is not None and mat is not None:
                    smc.set_material(0, mat)
                pt = actor_subsys.spawn_actor_from_class(unreal.PointLight, unreal.Vector(loc[0], loc[1], loc[2] - 250.0), unreal.Rotator(0.0, 0.0, 0.0))
                if pt is not None:
                    pt.set_actor_label(f"Light_{label}")
                    pt.set_folder_path("Harare/Emissive_Billboards")
                    plc = pt.get_component_by_class(unreal.PointLightComponent)
                    if plc is not None:
                        plc.set_intensity(14000.0)
                        plc.set_attenuation_radius(3200.0)
                        plc.set_light_color(unreal.LinearColor(rgb[0], rgb[1], rgb[2], 1.0))
                count += 1
    return count


def run() -> dict[str, int]:
    unreal.EditorLoadingAndSavingUtils.load_map(TARGET_MAP_PATH)
    apply_blue_hour_lighting()
    puddles = upgrade_wet_asphalt_and_spawn_puddles()
    billboards = spawn_fake_harare_billboards_and_streetlamps()
    unreal.EditorLoadingAndSavingUtils.save_current_level()
    unreal.log(f"[NWH-05-BlueHour] Upgraded L_Harare_Persistent: blue-hour sky, {puddles} reflective puddles, {billboards} fake Harare LED billboards.")
    return {"puddles": puddles, "billboards": billboards}


if __name__ == "__main__":
    run()
