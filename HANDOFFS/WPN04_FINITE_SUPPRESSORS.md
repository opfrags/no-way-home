# WPN-04: Bheki's Finite Suppressors — Handoff

- **Repository**: `opfrags/no-way-home` (*No Way Home*, Godot 4.3 Forward+, strict-typed GDScript)
- **Setting**: 100% Harare, Zimbabwe — crafted at **Bheki's Graniteside Foundry** (Graniteside Industrial Area, Harare)
- **Date**: 2026-12-18

## Overview

WPN-04 delivers two finite-durability pistol suppressors fabricated by Bheki in Graniteside Foundry for the **CZ-75** threaded barrel collar (`M13.5x1 LH`), while explicitly rejecting the **Tokarev TT-33** (non-threaded barrel with tight slide bushing).

| Variant | ID | Durability | Blowout Trigger | Attenuation Curve (dB) | Blowout Attenuation | Dimensions |
| --- | --- | --- | --- | --- | --- | --- |
| **Mk. I Oil-Filter Suppressor** | `wpn04_mk1_oil_filter` | 4 shots | Shot 5 | `32.0 -> 29.0 -> 24.5 -> 19.0` | `2.0 dB` (`1.65x` dispersion) | `155 mm x 68 mm` |
| **Mk. II Machined Monocore Suppressor** | `wpn04_mk2_monocore` | 10 shots | Shot 11 | `34.5 -> 33.8 -> 33.0 -> 32.0 -> 30.8 -> 29.5 -> 28.0 -> 26.5 -> 24.8 -> 22.5` | `3.5 dB` (`1.30x` dispersion) | `180 mm x 34 mm` |

## 3D PBR Assets & CC0 Attribution

- **Blender Generator**: `assets/blender/weapons/wpn04_suppressors/build_wpn04_suppressors_pbr.py`
- **Exported GLB**: `assets/models/weapons/wpn04_suppressors_pbr.glb` (contains `WPN04_Suppressor_Mk1` and `WPN04_Suppressor_Mk2`, oriented along `-Z` forward / `+Y` up for Godot 4.3)
- **Cycles Preview Render**: `assets/renders/wpn04/preview_wpn04_suppressors.png` (`960x540`, `samples=16`, `use_denoising=False`, `world.cycles.sampling_method="MANUAL"`, `sample_map_resolution=128`, rendered via `blender -b -t 2`)
- **Poly Haven CC0 1K PBR Maps**:
  - `blue_metal_plate` (1K Diffuse, Roughness, OpenGL Normal) — weathered matte automotive blue canister body, desaturated brushed lathe-turned steel
  - `rusty_metal_02` (1K Diffuse, Roughness, OpenGL Normal) — Graniteside Foundry weld bead, rolled canister crimp rust, carbon-fouled muzzle vents, and surface grime blending
  - `metal_plate` (1K Diffuse, Roughness, OpenGL Normal) — studio foundry diamond-plate workbench

## Godot 4.3 Integration

- **Data**: `data/weapons/wpn04_suppressors.json` defines durability, progressive dB attenuation curves, blowout multipliers, CZ-75 allowlist, and TT-33 rejection messaging.
- **Runtime Script**: `scripts/weapons/wpn04_suppressor_system.gd` (`class_name WPN04SuppressorSystem`, strict-typed GDScript)
  - `can_attach_to_weapon(weapon_id: String) -> bool` & `attach_to_weapon(weapon_id: String) -> Dictionary`
  - `register_shot() -> Dictionary` (tracks countdown, progressive dB attenuation, AI hearing radius, `SuppressorState` transitions, and emits `shot_fired` / `baffle_blowout`)
  - `_sync_mesh_visibility()` automatically isolates `WPN04_Suppressor_Mk1` vs `WPN04_Suppressor_Mk2` from the shared GLB.
- **Scenes**:
  - `scenes/weapons/wpn04_suppressor_mk1.tscn` (`MuzzleExitMarker` at `(0, 0, -0.155)`)
  - `scenes/weapons/wpn04_suppressor_mk2.tscn` (`MuzzleExitMarker` at `(0, 0, -0.180)`)
- **Unit Tests**: `tests/test_wpn04_suppressors.gd` (run via `godot --headless --script res://tests/test_wpn04_suppressors.gd`).

## Verification

- GLB binary header (`glTF` v2) and exported node hierarchies (`WPN04_Suppressor_Mk1`, `WPN04_Suppressor_Mk2`) verified.
- Preview PNG (`960x540`) visually inspected: confirms matte blue/yellow oil-filter canister with machined thread adapter and fluted nose dome (Mk. I) alongside lathe-turned diamond-knurled steel monocore with end-cap vents and blue-purple-bronze heat discoloration (Mk. II).
- JSON schema, `.tscn` resource paths, and strict-typed GDScript syntax/logic verified.
