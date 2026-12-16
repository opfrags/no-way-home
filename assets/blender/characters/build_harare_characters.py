#!/usr/bin/env python3
"""
P3-08: Harare Crew & ZRP 3D Character Placeholder Meshes Generator
Project: No Way Home (Godot 4, Harare, Zimbabwe)

Generates 4 distinct humanoid placeholder character meshes (.glb, binary glTF 2.0):
  - munashe.glb     (Lead protagonist: 1.78m, athletic build, terracotta hoodie, crossbody pack)
  - tariro.glb      (Tech/intel crew: 1.66m, lean build, deep teal jacket, braided bun, tech backpack)
  - gary.glb        (Heavy/mechanic:  1.88m, broad/stocky build, mustard-olive work vest, cap, tool belt)
  - zrp_officer.glb (ZRP Officer:     1.82m, structured uniform, peaked cap, hi-vis vest, brass badge, duty belt)

Usage (Headless Blender):
    blender --background --python assets/blender/characters/build_harare_characters.py
    blender --background --python assets/blender/characters/build_harare_characters.py -- --output-dir /path/to/out

Usage (Standalone Python 3 glTF 2.0 binary fallback when bpy is unavailable):
    python3 assets/blender/characters/build_harare_characters.py [--output-dir /path/to/out]
"""

from __future__ import annotations

import json
import math
import os
import struct
import sys
from pathlib import Path
from typing import Any, Dict, List, Tuple

try:
    import bpy  # type: ignore
    HAS_BPY = True
except ImportError:
    HAS_BPY = False


# =============================================================================
# Character Specifications (Meters, Right-Handed Y-Up, Feet Grounded at Y=0.0)
# Each part is defined in glTF Y-up coordinates:
#   - type: "box" | "cylinder" | "sphere"
#   - pos: (x, y, z) center in meters (+Y up, +Z forward)
#   - size:
#       box:      (width_x, height_y, depth_z)
#       cylinder: (radius_bottom, radius_top, height_y)
#       sphere:   (radius_x, radius_y, radius_z)
#   - rot_deg: optional (rx, ry, rz) Euler rotation in degrees
#   - mat: material key defined in character["materials"]
# =============================================================================

CHARACTER_SPECS: Dict[str, Dict[str, Any]] = {
    "munashe": {
        "display_name": "Munashe",
        "role": "Lead Protagonist / Harare Courier",
        "height_m": 1.78,
        "materials": {
            "skin":    {"baseColor": [0.34, 0.20, 0.12, 1.0], "metallic": 0.0,  "roughness": 0.68},
            "hair":    {"baseColor": [0.05, 0.04, 0.04, 1.0], "metallic": 0.0,  "roughness": 0.90},
            "hoodie":  {"baseColor": [0.72, 0.30, 0.14, 1.0], "metallic": 0.0,  "roughness": 0.85},
            "pants":   {"baseColor": [0.14, 0.16, 0.19, 1.0], "metallic": 0.0,  "roughness": 0.88},
            "shoes":   {"baseColor": [0.86, 0.84, 0.78, 1.0], "metallic": 0.0,  "roughness": 0.60},
            "bag":     {"baseColor": [0.18, 0.12, 0.08, 1.0], "metallic": 0.05, "roughness": 0.55},
        },
        "parts": [
            # Footwear (Y: 0.00 -> 0.10)
            {"name": "shoe_l",      "type": "box",      "pos": (-0.10, 0.05,  0.03), "size": (0.11, 0.10, 0.25), "mat": "shoes"},
            {"name": "shoe_r",      "type": "box",      "pos": ( 0.10, 0.05,  0.03), "size": (0.11, 0.10, 0.25), "mat": "shoes"},
            # Cargo legs (Y: 0.10 -> 0.86)
            {"name": "leg_l",       "type": "cylinder", "pos": (-0.10, 0.48,  0.00), "size": (0.068, 0.088, 0.76), "mat": "pants"},
            {"name": "leg_r",       "type": "cylinder", "pos": ( 0.10, 0.48,  0.00), "size": (0.068, 0.088, 0.76), "mat": "pants"},
            {"name": "cargo_pkt_l", "type": "box",      "pos": (-0.17, 0.56,  0.00), "size": (0.04, 0.14, 0.11), "mat": "pants"},
            {"name": "cargo_pkt_r", "type": "box",      "pos": ( 0.17, 0.56,  0.00), "size": (0.04, 0.14, 0.11), "mat": "pants"},
            # Pelvis / waist
            {"name": "pelvis",      "type": "box",      "pos": ( 0.00, 0.90,  0.00), "size": (0.33, 0.14, 0.21), "mat": "pants"},
            # Hoodie torso (Y: 0.96 -> 1.46)
            {"name": "torso",       "type": "box",      "pos": ( 0.00, 1.21,  0.00), "size": (0.40, 0.50, 0.24), "mat": "hoodie"},
            {"name": "hood_collar", "type": "cylinder", "pos": ( 0.00, 1.47, -0.04), "size": (0.14, 0.12, 0.09), "mat": "hoodie"},
            # Arms + hands
            {"name": "arm_l",       "type": "cylinder", "pos": (-0.26, 1.18,  0.00), "size": (0.052, 0.064, 0.54), "mat": "hoodie"},
            {"name": "arm_r",       "type": "cylinder", "pos": ( 0.26, 1.18,  0.00), "size": (0.052, 0.064, 0.54), "mat": "hoodie"},
            {"name": "hand_l",      "type": "sphere",   "pos": (-0.26, 0.88,  0.01), "size": (0.045, 0.055, 0.045), "mat": "skin"},
            {"name": "hand_r",      "type": "sphere",   "pos": ( 0.26, 0.88,  0.01), "size": (0.045, 0.055, 0.045), "mat": "skin"},
            # Crossbody courier sling bag
            {"name": "sling_strap", "type": "box",      "pos": ( 0.00, 1.22,  0.125), "size": (0.05, 0.52, 0.025), "rot_deg": (0.0, 0.0, 35.0), "mat": "bag"},
            {"name": "sling_pack",  "type": "box",      "pos": ( 0.14, 1.05, -0.15),  "size": (0.18, 0.24, 0.09),  "mat": "bag"},
            # Neck, head, short cropped fade
            {"name": "neck",        "type": "cylinder", "pos": ( 0.00, 1.50,  0.00), "size": (0.055, 0.052, 0.09), "mat": "skin"},
            {"name": "head",        "type": "sphere",   "pos": ( 0.00, 1.64,  0.01), "size": (0.105, 0.125, 0.115), "mat": "skin"},
            {"name": "hair_cap",    "type": "sphere",   "pos": ( 0.00, 1.69, -0.01), "size": (0.106, 0.090, 0.112), "mat": "hair"},
        ],
    },
    "tariro": {
        "display_name": "Tariro",
        "role": "Tech & Intel Crew",
        "height_m": 1.66,
        "materials": {
            "skin":     {"baseColor": [0.30, 0.17, 0.10, 1.0], "metallic": 0.0,  "roughness": 0.66},
            "hair":     {"baseColor": [0.04, 0.03, 0.03, 1.0], "metallic": 0.0,  "roughness": 0.88},
            "jacket":   {"baseColor": [0.09, 0.42, 0.38, 1.0], "metallic": 0.0,  "roughness": 0.78},
            "denim":    {"baseColor": [0.14, 0.22, 0.38, 1.0], "metallic": 0.0,  "roughness": 0.85},
            "boots":    {"baseColor": [0.10, 0.09, 0.09, 1.0], "metallic": 0.05, "roughness": 0.45},
            "techpack": {"baseColor": [0.82, 0.58, 0.14, 1.0], "metallic": 0.15, "roughness": 0.50},
        },
        "parts": [
            # High-top boots (Y: 0.00 -> 0.14)
            {"name": "boot_l",      "type": "box",      "pos": (-0.085, 0.07, 0.025), "size": (0.095, 0.14, 0.22), "mat": "boots"},
            {"name": "boot_r",      "type": "box",      "pos": ( 0.085, 0.07, 0.025), "size": (0.095, 0.14, 0.22), "mat": "boots"},
            # Lean denim legs (Y: 0.14 -> 0.82)
            {"name": "leg_l",       "type": "cylinder", "pos": (-0.085, 0.48, 0.00), "size": (0.055, 0.074, 0.68), "mat": "denim"},
            {"name": "leg_r",       "type": "cylinder", "pos": ( 0.085, 0.48, 0.00), "size": (0.055, 0.074, 0.68), "mat": "denim"},
            # Hips / waist
            {"name": "pelvis",      "type": "box",      "pos": ( 0.00,  0.86, 0.00), "size": (0.31, 0.13, 0.19), "mat": "denim"},
            # Cropped teal utility jacket (Y: 0.92 -> 1.36)
            {"name": "torso_lower", "type": "cylinder", "pos": ( 0.00,  1.02, 0.00), "size": (0.14, 0.13, 0.18), "mat": "jacket"},
            {"name": "torso_upper", "type": "box",      "pos": ( 0.00,  1.22, 0.00), "size": (0.34, 0.28, 0.20), "mat": "jacket"},
            # Tech backpack
            {"name": "backpack",    "type": "box",      "pos": ( 0.00,  1.16, -0.16), "size": (0.24, 0.32, 0.12), "mat": "techpack"},
            # Arms + hands
            {"name": "arm_l",       "type": "cylinder", "pos": (-0.22,  1.12, 0.00), "size": (0.042, 0.052, 0.48), "mat": "jacket"},
            {"name": "arm_r",       "type": "cylinder", "pos": ( 0.22,  1.12, 0.00), "size": (0.042, 0.052, 0.48), "mat": "jacket"},
            {"name": "hand_l",      "type": "sphere",   "pos": (-0.22,  0.85, 0.01), "size": (0.038, 0.048, 0.038), "mat": "skin"},
            {"name": "hand_r",      "type": "sphere",   "pos": ( 0.22,  0.85, 0.01), "size": (0.038, 0.048, 0.038), "mat": "skin"},
            # Neck, head, crown braided bun
            {"name": "neck",        "type": "cylinder", "pos": ( 0.00,  1.40, 0.00), "size": (0.046, 0.044, 0.08), "mat": "skin"},
            {"name": "head",        "type": "sphere",   "pos": ( 0.00,  1.53, 0.01), "size": (0.095, 0.112, 0.104), "mat": "skin"},
            {"name": "hair_base",   "type": "sphere",   "pos": ( 0.00,  1.56, -0.015), "size": (0.100, 0.095, 0.105), "mat": "hair"},
            {"name": "hair_bun",    "type": "sphere",   "pos": ( 0.00,  1.64, -0.045), "size": (0.072, 0.068, 0.072), "mat": "hair"},
        ],
    },
    "gary": {
        "display_name": "Gary",
        "role": "Heavy / Mechanic Crew",
        "height_m": 1.88,
        "materials": {
            "skin":      {"baseColor": [0.42, 0.27, 0.18, 1.0], "metallic": 0.0,  "roughness": 0.68},
            "vest":      {"baseColor": [0.62, 0.52, 0.16, 1.0], "metallic": 0.0,  "roughness": 0.80},
            "shirt":     {"baseColor": [0.16, 0.16, 0.17, 1.0], "metallic": 0.0,  "roughness": 0.88},
            "trousers":  {"baseColor": [0.28, 0.21, 0.15, 1.0], "metallic": 0.0,  "roughness": 0.86},
            "boots":     {"baseColor": [0.14, 0.10, 0.07, 1.0], "metallic": 0.05, "roughness": 0.55},
            "cap":       {"baseColor": [0.18, 0.24, 0.16, 1.0], "metallic": 0.0,  "roughness": 0.85},
            "metal":     {"baseColor": [0.72, 0.74, 0.76, 1.0], "metallic": 0.85, "roughness": 0.32},
        },
        "parts": [
            # Heavy work boots (Y: 0.00 -> 0.12)
            {"name": "boot_l",      "type": "box",      "pos": (-0.125, 0.06, 0.035), "size": (0.13, 0.12, 0.28), "mat": "boots"},
            {"name": "boot_r",      "type": "box",      "pos": ( 0.125, 0.06, 0.035), "size": (0.13, 0.12, 0.28), "mat": "boots"},
            # Thick legs (Y: 0.12 -> 0.90)
            {"name": "leg_l",       "type": "cylinder", "pos": (-0.125, 0.51, 0.00), "size": (0.085, 0.108, 0.78), "mat": "trousers"},
            {"name": "leg_r",       "type": "cylinder", "pos": ( 0.125, 0.51, 0.00), "size": (0.085, 0.108, 0.78), "mat": "trousers"},
            # Pelvis + heavy tool belt
            {"name": "pelvis",      "type": "box",      "pos": ( 0.00,  0.95, 0.00), "size": (0.42, 0.16, 0.27), "mat": "trousers"},
            {"name": "tool_belt",   "type": "box",      "pos": ( 0.00,  1.02, 0.00), "size": (0.45, 0.06, 0.29), "mat": "boots"},
            {"name": "belt_buckle", "type": "box",      "pos": ( 0.00,  1.02, 0.15), "size": (0.08, 0.065, 0.025), "mat": "metal"},
            {"name": "tool_pouch",  "type": "box",      "pos": ( 0.24,  0.97, 0.03), "size": (0.08, 0.13, 0.12), "mat": "boots"},
            # Broad muscular torso + mechanic vest (Y: 1.03 -> 1.56)
            {"name": "torso_vest",  "type": "box",      "pos": ( 0.00,  1.30, 0.00), "size": (0.50, 0.54, 0.30), "mat": "vest"},
            # Muscular arms (short sleeve + bare forearms)
            {"name": "sleeve_l",    "type": "cylinder", "pos": (-0.33,  1.42, 0.00), "size": (0.082, 0.092, 0.24), "mat": "shirt"},
            {"name": "sleeve_r",    "type": "cylinder", "pos": ( 0.33,  1.42, 0.00), "size": (0.082, 0.092, 0.24), "mat": "shirt"},
            {"name": "forearm_l",   "type": "cylinder", "pos": (-0.33,  1.14, 0.00), "size": (0.062, 0.076, 0.34), "mat": "skin"},
            {"name": "forearm_r",   "type": "cylinder", "pos": ( 0.33,  1.14, 0.00), "size": (0.062, 0.076, 0.34), "mat": "skin"},
            {"name": "hand_l",      "type": "sphere",   "pos": (-0.33,  0.94, 0.01), "size": (0.056, 0.065, 0.056), "mat": "skin"},
            {"name": "hand_r",      "type": "sphere",   "pos": ( 0.33,  0.94, 0.01), "size": (0.056, 0.065, 0.056), "mat": "skin"},
            # Thick neck, head, mechanic cap
            {"name": "neck",        "type": "cylinder", "pos": ( 0.00,  1.60, 0.00), "size": (0.075, 0.070, 0.09), "mat": "skin"},
            {"name": "head",        "type": "sphere",   "pos": ( 0.00,  1.73, 0.01), "size": (0.118, 0.132, 0.124), "mat": "skin"},
            {"name": "cap_dome",    "type": "sphere",   "pos": ( 0.00,  1.80, 0.00), "size": (0.122, 0.082, 0.128), "mat": "cap"},
            {"name": "cap_visor",   "type": "box",      "pos": ( 0.00,  1.78, 0.13), "size": (0.18,  0.02,  0.10), "mat": "cap"},
        ],
    },
    "zrp_officer": {
        "display_name": "ZRP Officer",
        "role": "Zimbabwe Republic Police Patrol",
        "height_m": 1.82,
        "materials": {
            "skin":      {"baseColor": [0.26, 0.15, 0.09, 1.0], "metallic": 0.0,  "roughness": 0.66},
            "shirt":     {"baseColor": [0.36, 0.41, 0.46, 1.0], "metallic": 0.0,  "roughness": 0.82},
            "trousers":  {"baseColor": [0.10, 0.14, 0.22, 1.0], "metallic": 0.0,  "roughness": 0.84},
            "hivis":     {"baseColor": [0.82, 0.88, 0.12, 1.0], "metallic": 0.05, "roughness": 0.42},
            "leather":   {"baseColor": [0.06, 0.06, 0.07, 1.0], "metallic": 0.10, "roughness": 0.28},
            "brass":     {"baseColor": [0.83, 0.66, 0.22, 1.0], "metallic": 0.90, "roughness": 0.25},
        },
        "parts": [
            # Polished black patrol boots (Y: 0.00 -> 0.12)
            {"name": "boot_l",      "type": "box",      "pos": (-0.105, 0.06, 0.03), "size": (0.11, 0.12, 0.26), "mat": "leather"},
            {"name": "boot_r",      "type": "box",      "pos": ( 0.105, 0.06, 0.03), "size": (0.11, 0.12, 0.26), "mat": "leather"},
            # Pressed uniform trousers (Y: 0.12 -> 0.88)
            {"name": "leg_l",       "type": "cylinder", "pos": (-0.105, 0.50, 0.00), "size": (0.066, 0.086, 0.76), "mat": "trousers"},
            {"name": "leg_r",       "type": "cylinder", "pos": ( 0.105, 0.50, 0.00), "size": (0.066, 0.086, 0.76), "mat": "trousers"},
            # Pelvis + duty belt + holster + baton
            {"name": "pelvis",      "type": "box",      "pos": ( 0.00,  0.93, 0.00), "size": (0.35, 0.14, 0.22), "mat": "trousers"},
            {"name": "duty_belt",   "type": "box",      "pos": ( 0.00,  0.99, 0.00), "size": (0.38, 0.055, 0.245), "mat": "leather"},
            {"name": "belt_buckle", "type": "box",      "pos": ( 0.00,  0.99, 0.13), "size": (0.065, 0.058, 0.02), "mat": "brass"},
            {"name": "holster_r",   "type": "box",      "pos": ( 0.21,  0.90, 0.02), "size": (0.06, 0.16, 0.10), "mat": "leather"},
            {"name": "baton_l",     "type": "cylinder", "pos": (-0.21,  0.84, -0.02), "size": (0.018, 0.020, 0.34), "mat": "leather"},
            # Structured uniform tunic + hi-vis patrol vest overlay + epaulettes + badge
            {"name": "torso_tunic", "type": "box",      "pos": ( 0.00,  1.24, 0.00), "size": (0.42, 0.50, 0.23), "mat": "shirt"},
            {"name": "hivis_vest",  "type": "box",      "pos": ( 0.00,  1.22, 0.00), "size": (0.435, 0.36, 0.248), "mat": "hivis"},
            {"name": "epaulette_l", "type": "box",      "pos": (-0.17,  1.50, 0.00), "size": (0.11, 0.022, 0.07), "mat": "trousers"},
            {"name": "epaulette_r", "type": "box",      "pos": ( 0.17,  1.50, 0.00), "size": (0.11, 0.022, 0.07), "mat": "trousers"},
            {"name": "chest_badge", "type": "box",      "pos": (-0.10,  1.34, 0.132), "size": (0.055, 0.065, 0.015), "mat": "brass"},
            # Uniform sleeves + hands
            {"name": "arm_l",       "type": "cylinder", "pos": (-0.27,  1.21, 0.00), "size": (0.052, 0.066, 0.54), "mat": "shirt"},
            {"name": "arm_r",       "type": "cylinder", "pos": ( 0.27,  1.21, 0.00), "size": (0.052, 0.066, 0.54), "mat": "shirt"},
            {"name": "hand_l",      "type": "sphere",   "pos": (-0.27,  0.91, 0.01), "size": (0.045, 0.055, 0.045), "mat": "skin"},
            {"name": "hand_r",      "type": "sphere",   "pos": ( 0.27,  0.91, 0.01), "size": (0.045, 0.055, 0.045), "mat": "skin"},
            # Neck, head, iconic ZRP peaked service cap
            {"name": "neck",        "type": "cylinder", "pos": ( 0.00,  1.53, 0.00), "size": (0.056, 0.054, 0.08), "mat": "skin"},
            {"name": "head",        "type": "sphere",   "pos": ( 0.00,  1.66, 0.01), "size": (0.104, 0.120, 0.112), "mat": "skin"},
            {"name": "cap_band",    "type": "cylinder", "pos": ( 0.00,  1.74, 0.01), "size": (0.108, 0.112, 0.05), "mat": "trousers"},
            {"name": "cap_crown",   "type": "cylinder", "pos": ( 0.00,  1.79, 0.01), "size": (0.112, 0.138, 0.055), "mat": "trousers"},
            {"name": "cap_visor",   "type": "box",      "pos": ( 0.00,  1.72, 0.12), "size": (0.18,  0.018, 0.095), "mat": "leather"},
            {"name": "cap_badge",   "type": "box",      "pos": ( 0.00,  1.77, 0.122), "size": (0.04, 0.042, 0.015), "mat": "brass"},
        ],
    },
}


# =============================================================================
# Headless Blender (bpy) Generator
# =============================================================================

def _gltf_to_blender_pos(pos: Tuple[float, float, float]) -> Tuple[float, float, float]:
    """Convert glTF right-handed Y-up (x, y, z) to Blender Z-up (x, -z, y)."""
    x, y, z = pos
    return (x, -z, y)


def _gltf_to_blender_rot(rot_deg: Tuple[float, float, float]) -> Tuple[float, float, float]:
    """Convert glTF Euler degrees to Blender radians."""
    rx, ry, rz = rot_deg
    return (math.radians(rx), math.radians(-rz), math.radians(ry))


def _clear_blender_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def _create_blender_material(name: str, spec: Dict[str, Any]):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    bsdf = nodes.get("Principled BSDF")
    if bsdf is None:
        bsdf = nodes.new(type="ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = tuple(spec["baseColor"])
    bsdf.inputs["Metallic"].default_value = float(spec["metallic"])
    bsdf.inputs["Roughness"].default_value = float(spec["roughness"])
    return mat


def _build_character_bpy(char_key: str, spec: Dict[str, Any], output_dir: Path) -> Path:
    _clear_blender_scene()

    root = bpy.data.objects.new(char_key, None)
    bpy.context.collection.objects.link(root)

    materials = {
        mat_key: _create_blender_material(f"{char_key}_{mat_key}", mat_spec)
        for mat_key, mat_spec in spec["materials"].items()
    }

    for part in spec["parts"]:
        ptype = part["type"]
        bx, by, bz = _gltf_to_blender_pos(part["pos"])
        sx, sy, sz = part["size"]

        if ptype == "box":
            bpy.ops.mesh.primitive_cube_add(size=1.0, location=(bx, by, bz))
            obj = bpy.context.active_object
            # glTF (width_x, height_y, depth_z) -> Blender (x, z_depth, y_height)
            obj.scale = (sx, sz, sy)
        elif ptype == "cylinder":
            r_bottom, r_top, height = sx, sy, sz
            bpy.ops.mesh.primitive_cone_add(
                vertices=16,
                radius1=r_bottom,
                radius2=r_top,
                depth=height,
                location=(bx, by, bz),
            )
            obj = bpy.context.active_object
        elif ptype == "sphere":
            bpy.ops.mesh.primitive_uv_sphere_add(
                segments=16,
                ring_count=12,
                radius=1.0,
                location=(bx, by, bz),
            )
            obj = bpy.context.active_object
            obj.scale = (sx, sz, sy)
        else:
            raise ValueError(f"Unsupported primitive type: {ptype}")

        obj.name = f"{char_key}_{part['name']}"
        if "rot_deg" in part:
            obj.rotation_euler = _gltf_to_blender_rot(part["rot_deg"])

        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        obj.data.materials.append(materials[part["mat"]])
        obj.parent = root

    out_path = output_dir / f"{char_key}.glb"
    bpy.ops.export_scene.gltf(
        filepath=str(out_path),
        export_format="GLB",
        export_yup=True,
        export_materials="EXPORT",
        export_normals=True,
    )
    return out_path


# =============================================================================
# Standalone Pure-Python Binary glTF 2.0 (.glb) Generator Fallback
# =============================================================================

def _rotate_vec(v: Tuple[float, float, float], rot_deg: Tuple[float, float, float]) -> Tuple[float, float, float]:
    x, y, z = v
    rx, ry, rz = (math.radians(a) for a in rot_deg)
    if rx:
        c, s = math.cos(rx), math.sin(rx)
        y, z = y * c - z * s, y * s + z * c
    if ry:
        c, s = math.cos(ry), math.sin(ry)
        x, z = x * c + z * s, -x * s + z * c
    if rz:
        c, s = math.cos(rz), math.sin(rz)
        x, y = x * c - y * s, x * s + y * c
    return (x, y, z)


def _normalize(v: Tuple[float, float, float]) -> Tuple[float, float, float]:
    length = math.sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2])
    if length < 1e-8:
        return (0.0, 1.0, 0.0)
    return (v[0] / length, v[1] / length, v[2] / length)


def _make_box_mesh(size: Tuple[float, float, float]) -> Tuple[List[Tuple[float, float, float]], List[Tuple[float, float, float]], List[int]]:
    hx, hy, hz = size[0] * 0.5, size[1] * 0.5, size[2] * 0.5
    # 6 faces, CCW outward winding
    faces = [
        # +Z front
        (( 0.0,  0.0,  1.0), [(-hx, -hy,  hz), ( hx, -hy,  hz), ( hx,  hy,  hz), (-hx,  hy,  hz)]),
        # -Z back
        (( 0.0,  0.0, -1.0), [( hx, -hy, -hz), (-hx, -hy, -hz), (-hx,  hy, -hz), ( hx,  hy, -hz)]),
        # +X right
        (( 1.0,  0.0,  0.0), [( hx, -hy,  hz), ( hx, -hy, -hz), ( hx,  hy, -hz), ( hx,  hy,  hz)]),
        # -X left
        ((-1.0,  0.0,  0.0), [(-hx, -hy, -hz), (-hx, -hy,  hz), (-hx,  hy,  hz), (-hx,  hy, -hz)]),
        # +Y top
        (( 0.0,  1.0,  0.0), [(-hx,  hy,  hz), ( hx,  hy,  hz), ( hx,  hy, -hz), (-hx,  hy, -hz)]),
        # -Y bottom
        (( 0.0, -1.0,  0.0), [(-hx, -hy, -hz), ( hx, -hy, -hz), ( hx, -hy,  hz), (-hx, -hy,  hz)]),
    ]
    positions: List[Tuple[float, float, float]] = []
    normals: List[Tuple[float, float, float]] = []
    indices: List[int] = []
    for n, quad in faces:
        base = len(positions)
        positions.extend(quad)
        normals.extend([n] * 4)
        indices.extend([base, base + 1, base + 2, base, base + 2, base + 3])
    return positions, normals, indices


def _make_cylinder_mesh(
    r_bottom: float, r_top: float, height: float, segments: int = 16
) -> Tuple[List[Tuple[float, float, float]], List[Tuple[float, float, float]], List[int]]:
    hy = height * 0.5
    positions: List[Tuple[float, float, float]] = []
    normals: List[Tuple[float, float, float]] = []
    indices: List[int] = []

    slope = (r_bottom - r_top) / max(height, 1e-6)

    # Side ring vertices (CCW viewed from outside)
    side_base = len(positions)
    for i in range(segments + 1):
        theta = (2.0 * math.pi * i) / segments
        cx, cz = math.cos(theta), math.sin(theta)
        n = _normalize((cx, slope, cz))
        positions.append((r_bottom * cx, -hy, r_bottom * cz))
        normals.append(n)
        positions.append((r_top * cx, hy, r_top * cz))
        normals.append(n)

    for i in range(segments):
        b0 = side_base + 2 * i
        t0 = b0 + 1
        b1 = b0 + 2
        t1 = b0 + 3
        # Outward CCW for (cos(t), y, sin(t))
        indices.extend([b0, t0, t1, b0, t1, b1])

    # Top cap (+Y)
    top_center = len(positions)
    positions.append((0.0, hy, 0.0))
    normals.append((0.0, 1.0, 0.0))
    for i in range(segments):
        theta = (2.0 * math.pi * i) / segments
        positions.append((r_top * math.cos(theta), hy, r_top * math.sin(theta)))
        normals.append((0.0, 1.0, 0.0))
    for i in range(segments):
        cur = top_center + 1 + i
        nxt = top_center + 1 + ((i + 1) % segments)
        indices.extend([top_center, nxt, cur])

    # Bottom cap (-Y)
    bot_center = len(positions)
    positions.append((0.0, -hy, 0.0))
    normals.append((0.0, -1.0, 0.0))
    for i in range(segments):
        theta = (2.0 * math.pi * i) / segments
        positions.append((r_bottom * math.cos(theta), -hy, r_bottom * math.sin(theta)))
        normals.append((0.0, -1.0, 0.0))
    for i in range(segments):
        cur = bot_center + 1 + i
        nxt = bot_center + 1 + ((i + 1) % segments)
        indices.extend([bot_center, cur, nxt])

    return positions, normals, indices


def _make_sphere_mesh(
    radii: Tuple[float, float, float], segments: int = 16, rings: int = 12
) -> Tuple[List[Tuple[float, float, float]], List[Tuple[float, float, float]], List[int]]:
    rx, ry, rz = radii
    positions: List[Tuple[float, float, float]] = []
    normals: List[Tuple[float, float, float]] = []
    indices: List[int] = []

    for r in range(rings + 1):
        phi = math.pi * r / rings  # 0 (north +Y) -> pi (south -Y)
        sp, cp = math.sin(phi), math.cos(phi)
        for s in range(segments + 1):
            theta = 2.0 * math.pi * s / segments
            st, ct = math.sin(theta), math.cos(theta)
            ux, uy, uz = sp * ct, cp, sp * st
            positions.append((rx * ux, ry * uy, rz * uz))
            normals.append(_normalize((ux / max(rx, 1e-6), uy / max(ry, 1e-6), uz / max(rz, 1e-6))))

    stride = segments + 1
    for r in range(rings):
        for s in range(segments):
            a = r * stride + s
            b = a + 1
            c = a + stride
            d = c + 1
            if r != 0:
                indices.extend([a, b, c])
            if r != rings - 1:
                indices.extend([b, d, c])

    return positions, normals, indices


def _build_character_glb_python(char_key: str, spec: Dict[str, Any], output_dir: Path) -> Path:
    bin_buf = bytearray()
    buffer_views: List[Dict[str, Any]] = []
    accessors: List[Dict[str, Any]] = []
    meshes: List[Dict[str, Any]] = []
    nodes: List[Dict[str, Any]] = []

    mat_keys = list(spec["materials"].keys())
    mat_index_map = {k: idx for idx, k in enumerate(mat_keys)}
    materials = [
        {
            "name": f"{char_key}_{k}",
            "pbrMetallicRoughness": {
                "baseColorFactor": [float(c) for c in spec["materials"][k]["baseColor"]],
                "metallicFactor": float(spec["materials"][k]["metallic"]),
                "roughnessFactor": float(spec["materials"][k]["roughness"]),
            },
        }
        for k in mat_keys
    ]

    def _append_bytes(raw: bytes, target: int) -> Tuple[int, int]:
        # Align to 4-byte boundary
        pad = (-len(bin_buf)) % 4
        if pad:
            bin_buf.extend(b"\x00" * pad)
        offset = len(bin_buf)
        bin_buf.extend(raw)
        bv_idx = len(buffer_views)
        buffer_views.append(
            {
                "buffer": 0,
                "byteOffset": offset,
                "byteLength": len(raw),
                "target": target,
            }
        )
        return bv_idx, len(raw)

    # Root node at index 0
    child_node_indices: List[int] = []
    nodes.append(
        {
            "name": char_key,
            "children": child_node_indices,
            "extras": {
                "display_name": spec["display_name"],
                "role": spec["role"],
                "height_m": spec["height_m"],
            },
        }
    )

    for part in spec["parts"]:
        ptype = part["type"]
        if ptype == "box":
            pos_list, norm_list, idx_list = _make_box_mesh(part["size"])
        elif ptype == "cylinder":
            pos_list, norm_list, idx_list = _make_cylinder_mesh(*part["size"])
        elif ptype == "sphere":
            pos_list, norm_list, idx_list = _make_sphere_mesh(part["size"])
        else:
            raise ValueError(f"Unsupported primitive type: {ptype}")

        rot_deg = part.get("rot_deg")
        tx, ty, tz = part["pos"]
        transformed_pos: List[Tuple[float, float, float]] = []
        transformed_norm: List[Tuple[float, float, float]] = []

        for p, n in zip(pos_list, norm_list):
            if rot_deg:
                p = _rotate_vec(p, rot_deg)
                n = _normalize(_rotate_vec(n, rot_deg))
            transformed_pos.append((p[0] + tx, p[1] + ty, p[2] + tz))
            transformed_norm.append(n)

        xs = [p[0] for p in transformed_pos]
        ys = [p[1] for p in transformed_pos]
        zs = [p[2] for p in transformed_pos]

        pos_bytes = b"".join(struct.pack("<fff", *p) for p in transformed_pos)
        norm_bytes = b"".join(struct.pack("<fff", *n) for n in transformed_norm)
        idx_bytes = b"".join(struct.pack("<H", i) for i in idx_list)

        pos_bv, _ = _append_bytes(pos_bytes, 34962)
        pos_acc = len(accessors)
        accessors.append(
            {
                "bufferView": pos_bv,
                "componentType": 5126,  # FLOAT
                "count": len(transformed_pos),
                "type": "VEC3",
                "min": [min(xs), min(ys), min(zs)],
                "max": [max(xs), max(ys), max(zs)],
            }
        )

        norm_bv, _ = _append_bytes(norm_bytes, 34962)
        norm_acc = len(accessors)
        accessors.append(
            {
                "bufferView": norm_bv,
                "componentType": 5126,  # FLOAT
                "count": len(transformed_norm),
                "type": "VEC3",
            }
        )

        idx_bv, _ = _append_bytes(idx_bytes, 34963)
        idx_acc = len(accessors)
        accessors.append(
            {
                "bufferView": idx_bv,
                "componentType": 5123,  # UNSIGNED_SHORT
                "count": len(idx_list),
                "type": "SCALAR",
                "min": [min(idx_list)],
                "max": [max(idx_list)],
            }
        )

        mesh_idx = len(meshes)
        meshes.append(
            {
                "name": f"{char_key}_{part['name']}",
                "primitives": [
                    {
                        "attributes": {"POSITION": pos_acc, "NORMAL": norm_acc},
                        "indices": idx_acc,
                        "material": mat_index_map[part["mat"]],
                        "mode": 4,  # TRIANGLES
                    }
                ],
            }
        )

        node_idx = len(nodes)
        nodes.append({"name": f"{char_key}_{part['name']}", "mesh": mesh_idx})
        child_node_indices.append(node_idx)

    # Pad BIN buffer to 4-byte boundary with 0x00
    bin_pad = (-len(bin_buf)) % 4
    if bin_pad:
        bin_buf.extend(b"\x00" * bin_pad)

    gltf_doc = {
        "asset": {
            "version": "2.0",
            "generator": "build_harare_characters.py (No Way Home P3-08)",
        },
        "scene": 0,
        "scenes": [{"name": char_key, "nodes": [0]}],
        "nodes": nodes,
        "meshes": meshes,
        "materials": materials,
        "accessors": accessors,
        "bufferViews": buffer_views,
        "buffers": [{"byteLength": len(bin_buf)}],
    }

    json_bytes = json.dumps(gltf_doc, separators=(",", ":")).encode("utf-8")
    json_pad = (-len(json_bytes)) % 4
    if json_pad:
        json_bytes += b" " * json_pad

    total_length = 12 + 8 + len(json_bytes) + 8 + len(bin_buf)
    header = struct.pack("<4sII", b"glTF", 2, total_length)
    json_chunk_header = struct.pack("<II", len(json_bytes), 0x4E4F534A)
    bin_chunk_header = struct.pack("<II", len(bin_buf), 0x004E4942)

    out_path = output_dir / f"{char_key}.glb"
    with open(out_path, "wb") as f:
        f.write(header)
        f.write(json_chunk_header)
        f.write(json_bytes)
        f.write(bin_chunk_header)
        f.write(bin_buf)

    return out_path


def _parse_output_dir(argv: List[str]) -> Path:
    # Support Blender's `--` argument separator as well as direct Python CLI
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    for i, arg in enumerate(argv):
        if arg == "--output-dir" and i + 1 < len(argv):
            return Path(argv[i + 1]).resolve()
    return Path(__file__).resolve().parent


def generate_all(output_dir: Path) -> List[Path]:
    output_dir.mkdir(parents=True, exist_ok=True)
    generated: List[Path] = []
    mode = "Blender bpy" if HAS_BPY else "Python glTF 2.0 binary"
    print(f"[P3-08] Generating Harare character meshes ({mode}) -> {output_dir}")
    for char_key, spec in CHARACTER_SPECS.items():
        if HAS_BPY:
            out_path = _build_character_bpy(char_key, spec, output_dir)
        else:
            out_path = _build_character_glb_python(char_key, spec, output_dir)
        generated.append(out_path)
        print(f"  - {out_path.name}: {out_path.stat().st_size:,} bytes ({spec['height_m']:.2f}m, {len(spec['parts'])} parts)")
    return generated


if __name__ == "__main__":
    out_dir = _parse_output_dir(sys.argv[1:])
    generate_all(out_dir)
