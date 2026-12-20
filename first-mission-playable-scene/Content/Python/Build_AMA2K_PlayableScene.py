"""
Build_AMA2K_PlayableScene.py
Zero-deprecation Unreal Engine 5.4 / 5.5 Editor Python builder for:
  No Way Home — First Mission Playable Scene
  AMA2K Fest (Milton Park / Old Hararians Sports Club, Harare, Zimbabwe)

Features:
  - Imports all 4 Hero SkeletalMeshes onto ONE shared 65-bone USkeleton
  - Imports all 5 V16 polished 24fps Animations (in-place + root motion + talk + fold arms + DSLR)
  - Imports all 4 Hero Props + 7 Modular Environment StaticMeshes + 231 HISM Crowd Instances
  - Imports all 5 Reference PBR Textures & builds real Emissive / PBR UE5 Materials
  - Builds exact Midnight Harare Festival Lighting, Volumetric Concert SpotLights,
    Old Hararians Stadium Floodlights, DSLR Interview Key Light, VIP Festoon Warm Glow,
    and Filmic Midnight PostProcessVolume matching the reference video atmosphere.
"""

import json
import os
import unreal

PROJECT_DIR = unreal.Paths.project_dir()
RAW_DIR = os.path.join(PROJECT_DIR, "Content", "RawAssets")

MAP_PACKAGE = "/Game/Maps/L_AMA2K_Fest_Harare"
CHAR_DEST = "/Game/Characters/AMA2K"
ANIM_DEST = "/Game/Animations/AMA2K"
PROP_DEST = "/Game/Props/AMA2K"
ENV_DEST = "/Game/Environment/AMA2K"
TEX_DEST = "/Game/Textures/AMA2K"
MAT_DEST = "/Game/Materials/AMA2K"
AUDIO_DEST = "/Game/Audio/AMA2K"


def bl_loc_to_ue(loc_m):
    return unreal.Vector(loc_m[0] * 100.0, -loc_m[1] * 100.0, loc_m[2] * 100.0)


def bl_yaw_to_ue(yaw_deg):
    return -yaw_deg + 90.0


def _ensure_dir(content_path):
    if not unreal.EditorAssetLibrary.does_directory_exist(content_path):
        unreal.EditorAssetLibrary.make_directory(content_path)


def _import_fbx(src_path, dest_path, options):
    if not os.path.isfile(src_path):
        unreal.log_warning(f"[AMA2K] Missing source file: {src_path}")
        return []
    _ensure_dir(dest_path)
    task = unreal.AssetImportTask()
    task.filename = src_path
    task.destination_path = dest_path
    task.replace_existing = True
    task.automated = True
    task.save = True
    task.options = options
    unreal.AssetToolsHelpers.get_asset_tools().import_asset_tasks([task])
    return list(task.imported_object_paths)


def import_textures():
    tex_dir = os.path.join(RAW_DIR, "Textures")
    if not os.path.isdir(tex_dir):
        return {}
    _ensure_dir(TEX_DEST)
    tasks = []
    for fn in sorted(os.listdir(tex_dir)):
        if fn.lower().endswith((".png", ".jpg", ".jpeg")):
            t = unreal.AssetImportTask()
            t.filename = os.path.join(tex_dir, fn)
            t.destination_path = TEX_DEST
            t.replace_existing = True
            t.automated = True
            t.save = True
            tasks.append(t)
    if tasks:
        unreal.AssetToolsHelpers.get_asset_tools().import_asset_tasks(tasks)
    loaded = {}
    for t in tasks:
        for p in t.imported_object_paths:
            asset = unreal.EditorAssetLibrary.load_asset(p)
            if asset:
                loaded[os.path.splitext(os.path.basename(t.filename))[0]] = asset
    unreal.log(f"[AMA2K] Imported {len(loaded)} reference PBR textures: {list(loaded.keys())}")
    return loaded


def create_pbr_material(mat_name, base_color=None, texture_asset=None, roughness=0.75, metallic=0.0, emissive_mult=0.0, emissive_color=None):
    _ensure_dir(MAT_DEST)
    full_path = f"{MAT_DEST}/{mat_name}"
    if unreal.EditorAssetLibrary.does_asset_exist(full_path):
        mat = unreal.EditorAssetLibrary.load_asset(full_path)
    else:
        factory = unreal.MaterialFactoryNew()
        mat = unreal.AssetToolsHelpers.get_asset_tools().create_asset(
            mat_name, MAT_DEST, unreal.Material, factory
        )
    if not mat:
        return None
    mel = unreal.MaterialEditingLibrary
    mel.delete_all_material_expressions(mat)

    if texture_asset is not None:
        tex_node = mel.create_material_expression(mat, unreal.MaterialExpressionTextureSample, -420, -120)
        tex_node.texture = texture_asset
        mel.connect_material_property(tex_node, "RGB", unreal.MaterialProperty.MP_BASE_COLOR)
        if emissive_mult > 0.0:
            mult = mel.create_material_expression(mat, unreal.MaterialExpressionMultiply, -160, 80)
            c_em = mel.create_material_expression(mat, unreal.MaterialExpressionConstant, -360, 140)
            c_em.r = float(emissive_mult)
            mel.connect_material_expressions(tex_node, "RGB", mult, "A")
            mel.connect_material_expressions(c_em, "", mult, "B")
            mel.connect_material_property(mult, "", unreal.MaterialProperty.MP_EMISSIVE_COLOR)
    elif base_color is not None:
        c_base = mel.create_material_expression(mat, unreal.MaterialExpressionConstant3Vector, -360, -120)
        c_base.constant = unreal.LinearColor(base_color[0], base_color[1], base_color[2], 1.0)
        mel.connect_material_property(c_base, "", unreal.MaterialProperty.MP_BASE_COLOR)

    if emissive_color is not None and emissive_mult > 0.0 and texture_asset is None:
        c_ec = mel.create_material_expression(mat, unreal.MaterialExpressionConstant3Vector, -360, 120)
        c_ec.constant = unreal.LinearColor(
            emissive_color[0] * emissive_mult,
            emissive_color[1] * emissive_mult,
            emissive_color[2] * emissive_mult,
            1.0,
        )
        mel.connect_material_property(c_ec, "", unreal.MaterialProperty.MP_EMISSIVE_COLOR)

    c_rough = mel.create_material_expression(mat, unreal.MaterialExpressionConstant, -260, 240)
    c_rough.r = float(roughness)
    mel.connect_material_property(c_rough, "", unreal.MaterialProperty.MP_ROUGHNESS)

    c_met = mel.create_material_expression(mat, unreal.MaterialExpressionConstant, -260, 320)
    c_met.r = float(metallic)
    mel.connect_material_property(c_met, "", unreal.MaterialProperty.MP_METALLIC)

    mel.recompile_material(mat)
    unreal.EditorAssetLibrary.save_loaded_asset(mat)
    return mat


def build_reference_materials(textures):
    mats = {}
    mats["stage_led"] = create_pbr_material(
        "M_AMA2K_StageLED_Emissive",
        texture_asset=textures.get("stage_led_center"),
        roughness=0.28,
        metallic=0.05,
        emissive_mult=6.5,
    )
    mats["vip_banner"] = create_pbr_material(
        "M_AMA2K_VIPBanner_Emissive",
        texture_asset=textures.get("vip_banner"),
        roughness=0.55,
        emissive_mult=2.8,
    )
    mats["camo_hat"] = create_pbr_material(
        "M_AMA2K_CamoBucketHat",
        texture_asset=textures.get("camo_woodland"),
        roughness=0.88,
    )
    mats["gen_red"] = create_pbr_material(
        "M_AMA2K_GenDecal_Red",
        texture_asset=textures.get("gen_decal_red"),
        roughness=0.45,
        metallic=0.25,
    )
    mats["gen_yellow"] = create_pbr_material(
        "M_AMA2K_GenDecal_Yellow",
        texture_asset=textures.get("gen_decal_yellow"),
        roughness=0.45,
        metallic=0.25,
    )
    mats["turf"] = create_pbr_material(
        "M_OldHararians_MidnightTurf",
        base_color=(0.032, 0.058, 0.028),
        roughness=0.86,
    )
    mats["festoon"] = create_pbr_material(
        "M_VIP_FestoonBulb_Emissive",
        base_color=(1.0, 0.82, 0.48),
        roughness=0.2,
        emissive_color=(1.0, 0.72, 0.30),
        emissive_mult=14.0,
    )
    mats["pyro"] = create_pbr_material(
        "M_AMA2K_PyroSpark_Emissive",
        base_color=(1.0, 0.88, 0.55),
        roughness=0.15,
        emissive_color=(1.0, 0.76, 0.28),
        emissive_mult=24.0,
    )
    return mats


def import_skeletal_mesh(fbx_name, shared_skeleton=None):
    src = os.path.join(RAW_DIR, "Characters", fbx_name)
    opts = unreal.FbxImportUI()
    opts.import_mesh = True
    opts.import_as_skeletal = True
    opts.import_animations = False
    opts.import_materials = True
    opts.import_textures = True
    opts.mesh_type_to_import = unreal.FBXImportType.FBXIT_SKELETAL_MESH
    if shared_skeleton is not None:
        opts.skeleton = shared_skeleton
    opts.skeletal_mesh_import_data.import_morph_targets = True
    opts.skeletal_mesh_import_data.update_skeleton_reference_pose = False
    opts.skeletal_mesh_import_data.use_t0_as_ref_pose = False
    opts.skeletal_mesh_import_data.convert_scene = True
    opts.skeletal_mesh_import_data.force_front_x_axis = False
    opts.skeletal_mesh_import_data.normal_import_method = (
        unreal.FBXNormalImportMethod.FBXNIM_IMPORT_NORMALS
    )
    return _import_fbx(src, CHAR_DEST, opts)


def import_animation(fbx_name, skeleton_asset):
    src = os.path.join(RAW_DIR, "Animations", fbx_name)
    opts = unreal.FbxImportUI()
    opts.import_mesh = False
    opts.import_as_skeletal = True
    opts.import_animations = True
    opts.import_materials = False
    opts.import_textures = False
    opts.skeleton = skeleton_asset
    opts.mesh_type_to_import = unreal.FBXImportType.FBXIT_ANIMATION
    opts.anim_sequence_import_data.animation_length = (
        unreal.FBXAnimationLengthImportType.FBXALIT_EXPORTED_TIME
    )
    opts.anim_sequence_import_data.use_default_sample_rate = False
    opts.anim_sequence_import_data.custom_sample_rate = 24
    opts.anim_sequence_import_data.convert_scene = True
    opts.anim_sequence_import_data.remove_redundant_keys = False
    return _import_fbx(src, ANIM_DEST, opts)


def import_static_mesh(subdir, fbx_name, dest_path, combine_meshes=True):
    src = os.path.join(RAW_DIR, subdir, fbx_name)
    opts = unreal.FbxImportUI()
    opts.import_mesh = True
    opts.import_as_skeletal = False
    opts.import_animations = False
    opts.import_materials = True
    opts.import_textures = True
    opts.mesh_type_to_import = unreal.FBXImportType.FBXIT_STATIC_MESH
    opts.static_mesh_import_data.combine_meshes = combine_meshes
    opts.static_mesh_import_data.auto_generate_collision = True
    opts.static_mesh_import_data.convert_scene = True
    opts.static_mesh_import_data.normal_import_method = (
        unreal.FBXNormalImportMethod.FBXNIM_IMPORT_NORMALS
    )
    return _import_fbx(src, dest_path, opts)


def import_audio():
    src = os.path.join(RAW_DIR, "Audio", "AMA2K_Fest_RefAudio.wav")
    if not os.path.isfile(src):
        return None
    _ensure_dir(AUDIO_DEST)
    task = unreal.AssetImportTask()
    task.filename = src
    task.destination_path = AUDIO_DEST
    task.replace_existing = True
    task.automated = True
    task.save = True
    unreal.AssetToolsHelpers.get_asset_tools().import_asset_tasks([task])
    return list(task.imported_object_paths)


def apply_matching_materials(mesh_asset, mats):
    if not mesh_asset or not hasattr(mesh_asset, "static_materials"):
        return
    for idx, smat in enumerate(mesh_asset.static_materials):
        sname = str(smat.material_slot_name).lower()
        if "led" in sname or "screen" in sname:
            if mats.get("stage_led"):
                mesh_asset.set_material(idx, mats["stage_led"])
        elif "vip" in sname and ("banner" in sname or "sign" in sname or "fascia" in sname):
            if mats.get("vip_banner"):
                mesh_asset.set_material(idx, mats["vip_banner"])
        elif "camo" in sname or "bucket" in sname:
            if mats.get("camo_hat"):
                mesh_asset.set_material(idx, mats["camo_hat"])
        elif "festoon" in sname or "bulb" in sname:
            if mats.get("festoon"):
                mesh_asset.set_material(idx, mats["festoon"])
        elif "pyro" in sname or "fw_" in sname or "spark" in sname or "firework" in sname:
            if mats.get("pyro"):
                mesh_asset.set_material(idx, mats["pyro"])
        elif "turf" in sname or "grass" in sname:
            if mats.get("turf"):
                mesh_asset.set_material(idx, mats["turf"])
    unreal.EditorAssetLibrary.save_loaded_asset(mesh_asset)


def spawn_static_mesh_actor(actor_sub, asset_path, label, loc_ue, rot_ue, scale_ue, mats=None):
    mesh = unreal.EditorAssetLibrary.load_asset(asset_path)
    if not mesh:
        unreal.log_warning(f"[AMA2K] Could not load StaticMesh: {asset_path}")
        return None
    if mats:
        apply_matching_materials(mesh, mats)
    actor = actor_sub.spawn_actor_from_class(unreal.StaticMeshActor, loc_ue, rot_ue)
    actor.set_actor_label(label)
    actor.set_actor_scale3d(scale_ue)
    actor.static_mesh_component.set_static_mesh(mesh)
    return actor


def spawn_skeletal_actor(actor_sub, sk_path, anim_path, label, loc_m, yaw_deg, scale_val):
    sk = unreal.EditorAssetLibrary.load_asset(sk_path)
    if not sk:
        unreal.log_warning(f"[AMA2K] Could not load SkeletalMesh: {sk_path}")
        return None
    loc_ue = bl_loc_to_ue(loc_m)
    rot_ue = unreal.Rotator(roll=0.0, pitch=0.0, yaw=bl_yaw_to_ue(yaw_deg))
    actor = actor_sub.spawn_actor_from_class(unreal.SkeletalMeshActor, loc_ue, rot_ue)
    actor.set_actor_label(label)
    actor.set_actor_scale3d(unreal.Vector(scale_val, scale_val, scale_val))
    smc = actor.skeletal_mesh_component
    smc.set_skeletal_mesh_asset(sk)
    if anim_path:
        anim = unreal.EditorAssetLibrary.load_asset(anim_path)
        if anim:
            smc.set_animation_mode(unreal.AnimationMode.ANIMATION_SINGLE_NODE)
            smc.set_animation(anim)
            smc.play(True)
    return actor


def _spawn_volumetric_spot(actor_sub, label, loc_m, pitch_deg, yaw_deg, intensity, color_rgb, inner_deg=10.0, outer_deg=24.0, radius_cm=4500.0, vol_scatter=10.0):
    sp = actor_sub.spawn_actor_from_class(
        unreal.SpotLight,
        bl_loc_to_ue(loc_m),
        unreal.Rotator(roll=0.0, pitch=pitch_deg, yaw=yaw_deg),
    )
    sp.set_actor_label(label)
    lc = sp.spot_light_component
    lc.set_intensity(float(intensity))
    lc.set_light_color(unreal.LinearColor(color_rgb[0], color_rgb[1], color_rgb[2], 1.0))
    lc.set_inner_cone_angle(float(inner_deg))
    lc.set_outer_cone_angle(float(outer_deg))
    lc.set_attenuation_radius(float(radius_cm))
    lc.set_editor_property("volumetric_scattering_intensity", float(vol_scatter))
    return sp


def build_midnight_harare_atmosphere(actor_sub):
    sky_atmo = actor_sub.spawn_actor_from_class(
        unreal.SkyAtmosphere, unreal.Vector(0, 0, 0), unreal.Rotator(roll=0.0, pitch=0.0, yaw=0.0)
    )
    sky_atmo.set_actor_label("Harare_Midnight_SkyAtmosphere")

    moon = actor_sub.spawn_actor_from_class(
        unreal.DirectionalLight,
        unreal.Vector(0, 0, 2000),
        unreal.Rotator(roll=0.0, pitch=-55.0, yaw=135.0),
    )
    moon.set_actor_label("Harare_Midnight_Moonlight")
    moon.light_component.set_intensity(0.18)
    moon.light_component.set_light_color(unreal.LinearColor(0.28, 0.38, 0.62, 1.0))

    sky_light = actor_sub.spawn_actor_from_class(
        unreal.SkyLight, unreal.Vector(0, 0, 500), unreal.Rotator(roll=0.0, pitch=0.0, yaw=0.0)
    )
    sky_light.set_actor_label("Harare_Midnight_SkyLight")
    sky_light.light_component.set_editor_property("real_time_capture", True)
    sky_light.light_component.set_intensity(0.08)
    sky_light.light_component.set_light_color(unreal.LinearColor(0.06, 0.09, 0.18, 1.0))

    fog = actor_sub.spawn_actor_from_class(
        unreal.ExponentialHeightFog,
        unreal.Vector(0, 0, 0),
        unreal.Rotator(roll=0.0, pitch=0.0, yaw=0.0),
    )
    fog.set_actor_label("AMA2K_Midnight_VolumetricHaze")
    fc = fog.component
    fc.set_editor_property("fog_density", 0.024)
    fc.set_editor_property("volumetric_fog", True)
    fc.set_editor_property("volumetric_fog_scattering_distribution", 0.72)
    fc.set_editor_property("volumetric_fog_extinction_scale", 1.6)
    fc.set_editor_property("fog_inscattering_luminance", unreal.LinearColor(0.025, 0.032, 0.075, 1.0))

    beam_specs = [
        ("Beam_Stage_Magenta_L1", [-6.5, 21.5, 7.6], 28.0, 75.0, 125000.0, (1.0, 0.10, 0.62)),
        ("Beam_Stage_Cyan_L2", [-3.2, 21.5, 7.8], 34.0, 95.0, 125000.0, (0.08, 0.84, 1.0)),
        ("Beam_Stage_Gold_C1", [0.0, 21.5, 8.2], 22.0, 90.0, 110000.0, (1.0, 0.72, 0.18)),
        ("Beam_Stage_Cyan_R1", [3.2, 21.5, 7.8], 34.0, 85.0, 125000.0, (0.08, 0.84, 1.0)),
        ("Beam_Stage_Magenta_R2", [6.5, 21.5, 7.6], 28.0, 105.0, 125000.0, (1.0, 0.10, 0.62)),
        ("Beam_Stage_CrowdWash", [0.0, 20.5, 7.0], -18.0, 90.0, 85000.0, (0.78, 0.22, 0.95)),
    ]
    for name, loc_m, pitch, yaw, inten, col in beam_specs:
        _spawn_volumetric_spot(actor_sub, name, loc_m, pitch, yaw, inten, col, 8.0, 20.0, 5200.0, 12.0)

    _spawn_volumetric_spot(
        actor_sub, "Floodlight_OldHararians_West", [-18.0, 26.0, 16.5], -32.0, 35.0, 180000.0, (0.86, 0.92, 1.0), 18.0, 42.0, 7500.0, 3.5
    )
    _spawn_volumetric_spot(
        actor_sub, "Floodlight_OldHararians_East", [18.0, 26.0, 16.5], -32.0, 145.0, 180000.0, (0.86, 0.92, 1.0), 18.0, 42.0, 7500.0, 3.5
    )
    _spawn_volumetric_spot(
        actor_sub, "Light_DSLR_OnCamera_LEDKey", [0.80, 4.25, 1.54], -6.0, 192.0, 2400.0, (1.0, 0.93, 0.84), 22.0, 48.0, 750.0, 1.8
    )

    for idx, vy in enumerate([8.5, 11.5, 14.5]):
        pt = actor_sub.spawn_actor_from_class(
            unreal.PointLight,
            bl_loc_to_ue([7.2, vy, 3.9]),
            unreal.Rotator(roll=0.0, pitch=0.0, yaw=0.0),
        )
        pt.set_actor_label(f"Light_VIP_FestoonWarm_{idx+1}")
        pt.point_light_component.set_intensity(8500.0)
        pt.point_light_component.set_light_color(unreal.LinearColor(1.0, 0.68, 0.28, 1.0))
        pt.point_light_component.set_attenuation_radius(1600.0)
        pt.point_light_component.set_editor_property("volumetric_scattering_intensity", 2.5)

    ppv = actor_sub.spawn_actor_from_class(
        unreal.PostProcessVolume, unreal.Vector(0, 0, 0), unreal.Rotator(roll=0.0, pitch=0.0, yaw=0.0)
    )
    ppv.set_actor_label("PPV_AMA2K_MidnightFilmic")
    ppv.set_editor_property("unbound", True)
    s = ppv.settings
    s.set_editor_property("override_auto_exposure_min_brightness", True)
    s.set_editor_property("auto_exposure_min_brightness", -1.2)
    s.set_editor_property("override_auto_exposure_max_brightness", True)
    s.set_editor_property("auto_exposure_max_brightness", 1.5)
    s.set_editor_property("override_auto_exposure_bias", True)
    s.set_editor_property("auto_exposure_bias", 0.25)
    s.set_editor_property("override_bloom_intensity", True)
    s.set_editor_property("bloom_intensity", 0.85)
    s.set_editor_property("override_bloom_threshold", True)
    s.set_editor_property("bloom_threshold", 0.8)
    s.set_editor_property("override_vignette_intensity", True)
    s.set_editor_property("vignette_intensity", 0.38)
    ppv.settings = s


def build_playable_scene():
    unreal.log("==============================================================")
    unreal.log("[AMA2K] Building First Mission Playable Scene (Midnight Harare)")
    unreal.log("==============================================================")

    textures = import_textures()
    mats = build_reference_materials(textures)

    guest_paths = import_skeletal_mesh("SK_Hero_Guest.fbx", shared_skeleton=None)
    shared_skel = None
    for p in guest_paths:
        asset = unreal.EditorAssetLibrary.load_asset(p)
        if isinstance(asset, unreal.SkeletalMesh):
            shared_skel = asset.skeleton
            break
    if shared_skel is None:
        shared_skel = unreal.EditorAssetLibrary.load_asset(f"{CHAR_DEST}/SK_Hero_Guest_Skeleton")

    import_skeletal_mesh("SK_Hero_Host.fbx", shared_skeleton=shared_skel)
    import_skeletal_mesh("SK_Hero_Cam.fbx", shared_skeleton=shared_skel)
    import_skeletal_mesh("SK_Feat_VIP_Guard.fbx", shared_skeleton=shared_skel)

    if shared_skel:
        for anim_fbx in [
            "A_AMA2K_Walk_InPlace.fbx",
            "A_AMA2K_Walk_RootMotion.fbx",
            "A_AMA2K_Idle_Talk.fbx",
            "A_AMA2K_Idle_FoldArms.fbx",
            "A_AMA2K_Cam_Handheld_DSLR.fbx",
        ]:
            import_animation(anim_fbx, shared_skel)

        rm_anim = unreal.EditorAssetLibrary.load_asset(f"{ANIM_DEST}/A_AMA2K_Walk_RootMotion")
        if rm_anim:
            rm_anim.set_editor_property("enable_root_motion", True)
            unreal.EditorAssetLibrary.save_loaded_asset(rm_anim)

    for prop_fbx in [
        "SM_Prop_Host_BucketHat.fbx",
        "SM_Prop_Host_BroadcastMic.fbx",
        "SM_Prop_DSLR_CinemaRig.fbx",
        "SM_Prop_Cam_Backpack.fbx",
    ]:
        import_static_mesh("Props", prop_fbx, PROP_DEST, combine_meshes=True)

    hat_mesh = unreal.EditorAssetLibrary.load_asset(f"{PROP_DEST}/SM_Prop_Host_BucketHat")
    if hat_mesh and mats.get("camo_hat"):
        hat_mesh.set_material(0, mats["camo_hat"])
        unreal.EditorAssetLibrary.save_loaded_asset(hat_mesh)

    env_modules = [
        ("SM_02_Stage_AMA2K.fbx", True),
        ("SM_03_VIP_Lounge.fbx", True),
        ("SM_04_Left_Perimeter.fbx", True),
        ("SM_05a_OH_TerrainAndGrass.fbx", True),
        ("SM_05b_OH_TreesAndFloodTowers.fbx", True),
        ("SM_08_Fireworks_Pyro.fbx", True),
        ("SM_06b_Crowd_Archetypes_Unique.fbx", False),
    ]
    for env_fbx, combine in env_modules:
        import_static_mesh("Environment", env_fbx, ENV_DEST, combine_meshes=combine)

    import_audio()

    level_sub = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem)
    actor_sub = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)

    _ensure_dir("/Game/Maps")
    level_sub.new_level(MAP_PACKAGE)

    origin = unreal.Vector(0.0, 0.0, 0.0)
    zero_rot = unreal.Rotator(roll=0.0, pitch=0.0, yaw=0.0)
    unit_scale = unreal.Vector(1.0, 1.0, 1.0)

    for mod_name in [
        "SM_02_Stage_AMA2K",
        "SM_03_VIP_Lounge",
        "SM_04_Left_Perimeter",
        "SM_05a_OH_TerrainAndGrass",
        "SM_05b_OH_TreesAndFloodTowers",
        "SM_08_Fireworks_Pyro",
    ]:
        spawn_static_mesh_actor(
            actor_sub, f"{ENV_DEST}/{mod_name}", mod_name, origin, zero_rot, unit_scale, mats=mats
        )

    crowd_json = os.path.join(RAW_DIR, "Environment", "crowd_instances.json")
    if os.path.isfile(crowd_json):
        with open(crowd_json, "r", encoding="utf-8") as f:
            cdata = json.load(f)
        by_arch = {}
        for inst in cdata.get("instances", []):
            by_arch.setdefault(inst["archetype"], []).append(inst)
        for arch_name, inst_list in by_arch.items():
            mesh_asset = unreal.EditorAssetLibrary.load_asset(f"{ENV_DEST}/{arch_name}")
            if not mesh_asset:
                continue
            holder = actor_sub.spawn_actor_from_class(unreal.Actor, origin, zero_rot)
            holder.set_actor_label(f"Crowd_HISM_{arch_name}")
            hism = unreal.HierarchicalInstancedStaticMeshComponent(holder)
            hism.set_static_mesh(mesh_asset)
            holder.set_editor_property("root_component", hism)
            for inst in inst_list:
                t = unreal.Transform(
                    location=bl_loc_to_ue(inst["location_m"]),
                    rotation=unreal.Rotator(
                        roll=0.0, pitch=0.0, yaw=bl_yaw_to_ue(inst["rotation_deg"][2])
                    ),
                    scale=unreal.Vector(*inst["scale"]),
                )
                hism.add_instance_world_space(t)
        unreal.log(f"[AMA2K] Placed {cdata.get('count', 0)} instanced festival crowd actors")

    spawn_skeletal_actor(
        actor_sub,
        f"{CHAR_DEST}/SK_Hero_Guest",
        f"{ANIM_DEST}/A_AMA2K_Walk_InPlace",
        "Hero_Guest_Protagonist",
        [-0.9407, 2.0501, 0.0],
        167.9817,
        0.9788,
    )
    spawn_skeletal_actor(
        actor_sub,
        f"{CHAR_DEST}/SK_Hero_Host",
        f"{ANIM_DEST}/A_AMA2K_Idle_Talk",
        "Hero_Host_SkitCreator",
        [0.42, 4.38, 0.0],
        -48.0,
        0.9624,
    )
    spawn_skeletal_actor(
        actor_sub,
        f"{CHAR_DEST}/SK_Hero_Cam",
        f"{ANIM_DEST}/A_AMA2K_Cam_Handheld_DSLR",
        "Hero_Cam_Operator",
        [1.28, 4.04, 0.0],
        -84.0,
        0.9570,
    )
    spawn_skeletal_actor(
        actor_sub,
        f"{CHAR_DEST}/SK_Feat_VIP_Guard",
        f"{ANIM_DEST}/A_AMA2K_Idle_FoldArms",
        "VIP_Lounge_Guard",
        [5.92, 12.18, 0.0],
        -22.0,
        0.9952,
    )

    pstart = actor_sub.spawn_actor_from_class(
        unreal.PlayerStart,
        bl_loc_to_ue([-0.9407, 2.0501, 0.92]),
        unreal.Rotator(roll=0.0, pitch=0.0, yaw=bl_yaw_to_ue(167.9817)),
    )
    pstart.set_actor_label("PlayerStart_AMA2K_Protagonist")

    trig = actor_sub.spawn_actor_from_class(
        unreal.TriggerSphere,
        bl_loc_to_ue([0.42, 4.38, 1.0]),
        zero_rot,
    )
    trig.set_actor_label("Trigger_TalkToSkitCreators_E")
    trig.collision_component.set_sphere_radius(220.0)

    sound_asset = unreal.EditorAssetLibrary.load_asset(f"{AUDIO_DEST}/AMA2K_Fest_RefAudio")
    if sound_asset:
        amb = actor_sub.spawn_actor_from_class(
            unreal.AmbientSound, bl_loc_to_ue([0.42, 4.38, 1.5]), zero_rot
        )
        amb.set_actor_label("AmbientSound_AMA2K_Fest")
        amb.audio_component.set_sound(sound_asset)

    build_midnight_harare_atmosphere(actor_sub)

    level_sub.save_current_level()
    unreal.EditorAssetLibrary.save_directory("/Game", only_if_is_dirty=False, recursive=True)
    unreal.log("[AMA2K] SUCCESS! Midnight Harare playable scene saved at /Game/Maps/L_AMA2K_Fest_Harare!")


if __name__ == "__main__":
    build_playable_scene()
