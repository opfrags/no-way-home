#!/usr/bin/env python3
"""
No Way Home (UE 5.4 / 5.5) - Step 01: DirectX PBR Texture & Master Material Auto-Importer.

Batch imports all DirectX-converted PBR textures from Content/Textures/ using
ue5_textures_manifest.json, enforces sRGB/CompressionSettings (TC_Normalmap with
srgb=False and flip_green_channel=False for pre-flipped DirectX -Y normals,
TC_Masks with srgb=False for _ORM/_R/_M/_AO), builds Master Materials
(M_NWH_MasterPBR, M_NWH_SkinSSS, M_NWH_CarPaint), and generates Material
Instance Constants (MI_*) for every discovered material set.
"""

from __future__ import annotations

import json
import os
from pathlib import Path
from typing import Any

import unreal

PROJECT_ROOT = Path(unreal.Paths.project_dir()).resolve()
CONTENT_DIR = Path(unreal.Paths.project_content_dir()).resolve()
TEXTURES_DIR = CONTENT_DIR / "Textures"
MANIFEST_PATH = TEXTURES_DIR / "ue5_textures_manifest.json"

MASTER_MAT_PATH = "/Game/Materials/Master"
INSTANCE_MAT_ROOT = "/Game/Materials/Instances"


def _log(msg: str) -> None:
    unreal.log(f"[NWH-01-Textures] {msg}")


def _warn(msg: str) -> None:
    unreal.log_warning(f"[NWH-01-Textures] {msg}")


def _resolve_compression(comp_name: str) -> unreal.TextureCompressionSettings:
    mapping = {
        "TC_Default": unreal.TextureCompressionSettings.TC_DEFAULT,
        "TC_Normalmap": unreal.TextureCompressionSettings.TC_NORMALMAP,
        "TC_Masks": unreal.TextureCompressionSettings.TC_MASKS,
        "TC_Grayscale": unreal.TextureCompressionSettings.TC_GRAYSCALE,
    }
    return mapping.get(comp_name, unreal.TextureCompressionSettings.TC_DEFAULT)


def _infer_texture_entry(png_path: Path) -> dict[str, Any]:
    rel = png_path.relative_to(TEXTURES_DIR)
    category = rel.parts[0] if len(rel.parts) > 1 else "Environment"
    stem = png_path.stem
    upper = stem.upper()

    if upper.endswith("_N") or "NRM_DX" in upper or "NORMAL" in upper:
        comp, srgb, map_type, dx_flipped = "TC_Normalmap", False, "Normal", True
    elif upper.endswith("_ORM"):
        comp, srgb, map_type, dx_flipped = "TC_Masks", False, "ORM", False
    elif upper.endswith("_R") or upper.endswith("_M") or upper.endswith("_AO"):
        comp, srgb, map_type, dx_flipped = "TC_Masks", False, "Mask", False
    else:
        comp, srgb, map_type, dx_flipped = "TC_Default", True, "Albedo", False

    base_set = stem
    for suffix in ("_ORM", "_N", "_D", "_R", "_M", "_AO"):
        if base_set.endswith(suffix):
            base_set = base_set[: -len(suffix)]
            break
    if base_set.startswith("T_"):
        base_set = base_set[2:]

    return {
        "ue5_rel": f"Content/Textures/{rel.as_posix()}",
        "ue5_asset_path": f"/Game/Textures/{rel.with_suffix('').as_posix()}",
        "category": category,
        "material_set": base_set,
        "map_type": map_type,
        "dx_normal_flipped": dx_flipped,
        "compression_settings": comp,
        "srgb": srgb,
    }


def _load_texture_entries() -> list[dict[str, Any]]:
    entries: list[dict[str, Any]] = []
    seen_rels: set[str] = set()

    if MANIFEST_PATH.exists():
        with MANIFEST_PATH.open("r", encoding="utf-8") as fh:
            data = json.load(fh)
        for item in data.get("textures", []):
            ue5_rel = item.get("ue5_rel", "")
            if ue5_rel:
                entries.append(item)
                seen_rels.add(ue5_rel.replace("\\", "/"))
        _log(f"Loaded {len(entries)} texture records from {MANIFEST_PATH}")
    else:
        _warn(f"Manifest not found at {MANIFEST_PATH}; scanning {TEXTURES_DIR}")

    if TEXTURES_DIR.exists():
        for ext in ("*.png", "*.jpg", "*.jpeg", "*.tga"):
            for file_path in sorted(TEXTURES_DIR.rglob(ext)):
                rel_key = f"Content/Textures/{file_path.relative_to(TEXTURES_DIR).as_posix()}"
                if rel_key not in seen_rels:
                    entries.append(_infer_texture_entry(file_path))
                    seen_rels.add(rel_key)
    return entries


def import_all_textures() -> tuple[list[dict[str, Any]], int]:
    entries = _load_texture_entries()
    if not entries:
        _warn("No textures discovered to import.")
        return [], 0

    asset_tools = unreal.AssetToolsHelpers.get_asset_tools()
    tasks: list[unreal.AssetImportTask] = []
    valid_entries: list[dict[str, Any]] = []

    for entry in entries:
        disk_path = PROJECT_ROOT / entry["ue5_rel"]
        if not disk_path.exists():
            _warn(f"Missing source texture on disk: {disk_path}")
            continue

        ue5_asset_path = entry["ue5_asset_path"]
        dest_folder, dest_name = ue5_asset_path.rsplit("/", 1)

        task = unreal.AssetImportTask()
        task.filename = str(disk_path)
        task.destination_path = dest_folder
        task.destination_name = dest_name
        task.automated = True
        task.replace_existing = True
        task.save = False
        tasks.append(task)
        valid_entries.append(entry)

    _log(f"Batch importing {len(tasks)} PBR textures into /Game/Textures/...")
    asset_tools.import_asset_tasks(tasks)

    configured = 0
    for entry in valid_entries:
        asset_path = entry["ue5_asset_path"]
        tex = unreal.EditorAssetLibrary.load_asset(asset_path)
        if not isinstance(tex, unreal.Texture2D):
            _warn(f"Texture failed to load after import: {asset_path}")
            continue

        comp_str = entry.get("compression_settings", "TC_Default")
        srgb = bool(entry.get("srgb", True))
        category = entry.get("category", "Environment")

        tex.set_editor_property("compression_settings", _resolve_compression(comp_str))
        tex.set_editor_property("srgb", srgb)

        if comp_str == "TC_Normalmap":
            # Green channel is already flipped to DirectX -Y on disk; do NOT double-flip!
            tex.set_editor_property("flip_green_channel", False)
            lod_group = (
                unreal.TextureGroup.TEXTUREGROUP_CHARACTER_NORMAL_MAP
                if category == "Characters"
                else unreal.TextureGroup.TEXTUREGROUP_WORLD_NORMAL_MAP
            )
            tex.set_editor_property("lod_group", lod_group)
        elif comp_str == "TC_Masks":
            tex.set_editor_property("lod_group", unreal.TextureGroup.TEXTUREGROUP_WORLD)

        tex.post_edit_change()
        unreal.EditorAssetLibrary.save_loaded_asset(tex, only_if_is_dirty=False)
        configured += 1

    _log(f"Configured and saved {configured}/{len(valid_entries)} DirectX PBR textures.")
    return valid_entries, configured


def _create_or_load_material(mat_name: str, folder: str = MASTER_MAT_PATH) -> unreal.Material:
    full_path = f"{folder}/{mat_name}"
    if unreal.EditorAssetLibrary.does_asset_exist(full_path):
        mat = unreal.EditorAssetLibrary.load_asset(full_path)
        if isinstance(mat, unreal.Material):
            unreal.MaterialEditingLibrary.delete_all_material_expressions(mat)
            return mat

    asset_tools = unreal.AssetToolsHelpers.get_asset_tools()
    factory = unreal.MaterialFactoryNew()
    mat = asset_tools.create_asset(mat_name, folder, unreal.Material, factory)
    return mat


def _add_tex_param(
    mat: unreal.Material,
    param_name: str,
    x: int,
    y: int,
    sampler_type: unreal.MaterialSamplerType | None = None,
) -> unreal.MaterialExpressionTextureSampleParameter2D:
    node = unreal.MaterialEditingLibrary.create_material_expression(
        mat, unreal.MaterialExpressionTextureSampleParameter2D, x, y
    )
    node.set_editor_property("parameter_name", param_name)
    if sampler_type is not None:
        node.set_editor_property("sampler_type", sampler_type)
    return node


def _add_scalar_param(
    mat: unreal.Material, param_name: str, default_val: float, x: int, y: int
) -> unreal.MaterialExpressionScalarParameter:
    node = unreal.MaterialEditingLibrary.create_material_expression(
        mat, unreal.MaterialExpressionScalarParameter, x, y
    )
    node.set_editor_property("parameter_name", param_name)
    node.set_editor_property("default_value", default_val)
    return node


def _add_vector_param(
    mat: unreal.Material,
    param_name: str,
    rgba: tuple[float, float, float, float],
    x: int,
    y: int,
) -> unreal.MaterialExpressionVectorParameter:
    node = unreal.MaterialEditingLibrary.create_material_expression(
        mat, unreal.MaterialExpressionVectorParameter, x, y
    )
    node.set_editor_property("parameter_name", param_name)
    node.set_editor_property("default_value", unreal.LinearColor(*rgba))
    return node


def build_master_pbr_material() -> unreal.Material:
    mat = _create_or_load_material("M_NWH_MasterPBR")
    mel = unreal.MaterialEditingLibrary

    uv_coord = mel.create_material_expression(mat, unreal.MaterialExpressionTextureCoordinate, -900, 0)
    uv_scale = _add_scalar_param(mat, "UVTiling", 1.0, -900, 120)
    uv_mul = mel.create_material_expression(mat, unreal.MaterialExpressionMultiply, -700, 0)
    mel.connect_material_expressions(uv_coord, "", uv_mul, "A")
    mel.connect_material_expressions(uv_scale, "", uv_mul, "B")

    # BaseColor
    albedo_tex = _add_tex_param(mat, "BaseColorTex", -450, -240, unreal.MaterialSamplerType.SAMPLERTYPE_COLOR)
    mel.connect_material_expressions(uv_mul, "", albedo_tex, "UVs")
    tint = _add_vector_param(mat, "BaseColorTint", (1.0, 1.0, 1.0, 1.0), -450, -40)
    albedo_mul = mel.create_material_expression(mat, unreal.MaterialExpressionMultiply, -180, -180)
    mel.connect_material_expressions(albedo_tex, "RGB", albedo_mul, "A")
    mel.connect_material_expressions(tint, "RGB", albedo_mul, "B")
    mel.connect_material_property(albedo_mul, "", unreal.MaterialProperty.MP_BASE_COLOR)

    # ORM (R=AO, G=Roughness, B=Metallic)
    orm_tex = _add_tex_param(mat, "ORMTex", -450, 180, unreal.MaterialSamplerType.SAMPLERTYPE_MASKS)
    mel.connect_material_expressions(uv_mul, "", orm_tex, "UVs")
    rough_scale = _add_scalar_param(mat, "RoughnessScale", 1.0, -450, 380)
    metal_scale = _add_scalar_param(mat, "MetallicScale", 1.0, -450, 480)

    rough_mul = mel.create_material_expression(mat, unreal.MaterialExpressionMultiply, -180, 220)
    mel.connect_material_expressions(orm_tex, "G", rough_mul, "A")
    mel.connect_material_expressions(rough_scale, "", rough_mul, "B")
    mel.connect_material_property(rough_mul, "", unreal.MaterialProperty.MP_ROUGHNESS)

    metal_mul = mel.create_material_expression(mat, unreal.MaterialExpressionMultiply, -180, 360)
    mel.connect_material_expressions(orm_tex, "B", metal_mul, "A")
    mel.connect_material_expressions(metal_scale, "", metal_mul, "B")
    mel.connect_material_property(metal_mul, "", unreal.MaterialProperty.MP_METALLIC)
    mel.connect_material_property(orm_tex, "R", unreal.MaterialProperty.MP_AMBIENT_OCCLUSION)

    # Normal (DirectX -Y)
    normal_tex = _add_tex_param(mat, "NormalTex", -450, 620, unreal.MaterialSamplerType.SAMPLERTYPE_NORMAL)
    mel.connect_material_expressions(uv_mul, "", normal_tex, "UVs")
    mel.connect_material_property(normal_tex, "RGB", unreal.MaterialProperty.MP_NORMAL)

    mel.recompile_material(mat)
    unreal.EditorAssetLibrary.save_loaded_asset(mat, only_if_is_dirty=False)
    _log("Created Master Material: /Game/Materials/Master/M_NWH_MasterPBR")
    return mat


def build_skin_sss_material() -> unreal.Material:
    mat = _create_or_load_material("M_NWH_SkinSSS")
    mat.set_editor_property("shading_model", unreal.MaterialShadingModel.MSM_SUBSURFACE_PROFILE)
    mel = unreal.MaterialEditingLibrary

    albedo_tex = _add_tex_param(mat, "BaseColorTex", -450, -200, unreal.MaterialSamplerType.SAMPLERTYPE_COLOR)
    melanin_tint = _add_vector_param(mat, "MelaninTint", (1.0, 1.0, 1.0, 1.0), -450, 0)
    albedo_mul = mel.create_material_expression(mat, unreal.MaterialExpressionMultiply, -180, -140)
    mel.connect_material_expressions(albedo_tex, "RGB", albedo_mul, "A")
    mel.connect_material_expressions(melanin_tint, "RGB", albedo_mul, "B")
    mel.connect_material_property(albedo_mul, "", unreal.MaterialProperty.MP_BASE_COLOR)

    rough_tex = _add_tex_param(mat, "ORMTex", -450, 200, unreal.MaterialSamplerType.SAMPLERTYPE_MASKS)
    rough_scale = _add_scalar_param(mat, "RoughnessScale", 0.55, -450, 400)
    rough_mul = mel.create_material_expression(mat, unreal.MaterialExpressionMultiply, -180, 240)
    mel.connect_material_expressions(rough_tex, "G", rough_mul, "A")
    mel.connect_material_expressions(rough_scale, "", rough_mul, "B")
    mel.connect_material_property(rough_mul, "", unreal.MaterialProperty.MP_ROUGHNESS)

    spec_param = _add_scalar_param(mat, "SpecularScale", 0.35, -180, 120)
    mel.connect_material_property(spec_param, "", unreal.MaterialProperty.MP_SPECULAR)

    opacity_param = _add_scalar_param(mat, "SubsurfaceOpacity", 0.85, -180, 360)
    mel.connect_material_property(opacity_param, "", unreal.MaterialProperty.MP_OPACITY)

    normal_tex = _add_tex_param(mat, "NormalTex", -450, 560, unreal.MaterialSamplerType.SAMPLERTYPE_NORMAL)
    mel.connect_material_property(normal_tex, "RGB", unreal.MaterialProperty.MP_NORMAL)

    mel.recompile_material(mat)
    unreal.EditorAssetLibrary.save_loaded_asset(mat, only_if_is_dirty=False)
    _log("Created Master Material: /Game/Materials/Master/M_NWH_SkinSSS")
    return mat


def build_car_paint_material() -> unreal.Material:
    mat = _create_or_load_material("M_NWH_CarPaint")
    mat.set_editor_property("shading_model", unreal.MaterialShadingModel.MSM_CLEAR_COAT)
    mel = unreal.MaterialEditingLibrary

    albedo_tex = _add_tex_param(mat, "BaseColorTex", -450, -200, unreal.MaterialSamplerType.SAMPLERTYPE_COLOR)
    paint_color = _add_vector_param(mat, "PaintColorTint", (1.0, 1.0, 1.0, 1.0), -450, 0)
    albedo_mul = mel.create_material_expression(mat, unreal.MaterialExpressionMultiply, -180, -140)
    mel.connect_material_expressions(albedo_tex, "RGB", albedo_mul, "A")
    mel.connect_material_expressions(paint_color, "RGB", albedo_mul, "B")
    mel.connect_material_property(albedo_mul, "", unreal.MaterialProperty.MP_BASE_COLOR)

    metallic = _add_scalar_param(mat, "Metallic", 0.85, -180, 40)
    roughness = _add_scalar_param(mat, "Roughness", 0.18, -180, 140)
    clear_coat = _add_scalar_param(mat, "ClearCoat", 1.0, -180, 240)
    clear_coat_rough = _add_scalar_param(mat, "ClearCoatRoughness", 0.06, -180, 340)

    mel.connect_material_property(metallic, "", unreal.MaterialProperty.MP_METALLIC)
    mel.connect_material_property(roughness, "", unreal.MaterialProperty.MP_ROUGHNESS)
    mel.connect_material_property(clear_coat, "", unreal.MaterialProperty.MP_CLEAR_COAT)
    mel.connect_material_property(clear_coat_rough, "", unreal.MaterialProperty.MP_CLEAR_COAT_ROUGHNESS)

    normal_tex = _add_tex_param(mat, "NormalTex", -450, 440, unreal.MaterialSamplerType.SAMPLERTYPE_NORMAL)
    mel.connect_material_property(normal_tex, "RGB", unreal.MaterialProperty.MP_NORMAL)

    mel.recompile_material(mat)
    unreal.EditorAssetLibrary.save_loaded_asset(mat, only_if_is_dirty=False)
    _log("Created Master Material: /Game/Materials/Master/M_NWH_CarPaint")
    return mat


def create_material_instances(
    entries: list[dict[str, Any]],
    master_pbr: unreal.Material,
    master_skin: unreal.Material,
    master_car: unreal.Material,
) -> int:
    sets: dict[tuple[str, str], dict[str, str]] = {}
    for entry in entries:
        cat = entry.get("category", "Environment")
        mat_set = entry.get("material_set", "")
        if not mat_set:
            continue
        bucket = sets.setdefault((cat, mat_set), {})
        mtype = entry.get("map_type", "Albedo")
        bucket[mtype] = entry["ue5_asset_path"]

    asset_tools = unreal.AssetToolsHelpers.get_asset_tools()
    factory = unreal.MaterialInstanceConstantFactoryNew()
    mel = unreal.MaterialEditingLibrary

    created = 0
    for (cat, mat_set), maps in sorted(sets.items()):
        mi_name = f"MI_{mat_set}"
        dest_folder = f"{INSTANCE_MAT_ROOT}/{cat}"
        full_path = f"{dest_folder}/{mi_name}"

        if unreal.EditorAssetLibrary.does_asset_exist(full_path):
            mi = unreal.EditorAssetLibrary.load_asset(full_path)
        else:
            mi = asset_tools.create_asset(mi_name, dest_folder, unreal.MaterialInstanceConstant, factory)

        if not isinstance(mi, unreal.MaterialInstanceConstant):
            continue

        lower_name = mat_set.lower()
        if cat == "Characters" and "skin" in lower_name:
            parent = master_skin
        elif cat == "Vehicles" and ("paint" in lower_name or "car" in lower_name or "body" in lower_name):
            parent = master_car
        else:
            parent = master_pbr

        mel.set_material_instance_parent(mi, parent)

        if "Albedo" in maps:
            tex = unreal.EditorAssetLibrary.load_asset(maps["Albedo"])
            if tex:
                mel.set_material_instance_texture_parameter_value(mi, "BaseColorTex", tex)
        if "Normal" in maps:
            tex = unreal.EditorAssetLibrary.load_asset(maps["Normal"])
            if tex:
                mel.set_material_instance_texture_parameter_value(mi, "NormalTex", tex)
        orm_key = "ORM" if "ORM" in maps else ("Roughness" if "Roughness" in maps else None)
        if orm_key and orm_key in maps:
            tex = unreal.EditorAssetLibrary.load_asset(maps[orm_key])
            if tex:
                mel.set_material_instance_texture_parameter_value(mi, "ORMTex", tex)

        mel.update_material_instance(mi)
        unreal.EditorAssetLibrary.save_loaded_asset(mi, only_if_is_dirty=False)
        created += 1

    _log(f"Created/updated {created} Material Instance Constants under {INSTANCE_MAT_ROOT}.")
    return created


def run() -> dict[str, Any]:
    _log("=== Starting Step 01: Textures & Master Materials ===")
    entries, tex_count = import_all_textures()
    master_pbr = build_master_pbr_material()
    master_skin = build_skin_sss_material()
    master_car = build_car_paint_material()
    mi_count = create_material_instances(entries, master_pbr, master_skin, master_car)
    result = {
        "step": "01_import_textures_and_materials",
        "textures_configured": tex_count,
        "master_materials": ["M_NWH_MasterPBR", "M_NWH_SkinSSS", "M_NWH_CarPaint"],
        "material_instances": mi_count,
    }
    _log(f"=== Completed Step 01: {json.dumps(result)} ===")
    return result


if __name__ == "__main__":
    run()
