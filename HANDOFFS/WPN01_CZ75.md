# HANDOFF: WPN-01 — Worn CZ-75 (9x19mm, 12-Round Capacity)

- **Project:** `opfrags/no-way-home` (*No Way Home* — Godot 4.3 Forward+, strict-typed GDScript, 100% Harare, Zimbabwe)
- **Date:** 2026-12-18
- **Status:** Complete & Visually Verified

## Scope Delivered
- **Worn CZ-75 (9x19mm, 12-rd cap earned in M04):** Hero PBR pistol featuring signature CZ-75 **internal slide rails**, tapered blued-steel slide with edge wear, rear serrations, right-side ejection port + extractor, 3-dot iron sights, smooth rounded Pre-B trigger guard, beavertail tang, DA/SA trigger, spur hammer, left-side safety/slide-stop/mag-release, and oiled checkered walnut grips.
- **Witness-Hole Magazine Check:** Detachable 12-round steel magazine (`Magazine_12rd`) with 6 staggered rear witness holes (`[2, 4, 6, 8, 10, 12]` rd thresholds) and visible stacked 9mm brass cartridges; `Wpn01Cz75Controller.begin_witness_hole_mag_check()` / `end_witness_hole_mag_check()` animate and expose exact diegetic readouts.
- **Physical 9x19mm Brass Casing Drop & Pickup:** Real-dimension `BrassCasing_9x19` (19.15mm × 9.93mm rim, extractor groove, hollow mouth, spent primer) spawned as a `RigidBody3D` from `EjectionPort_Socket` with an `Area3D` pickup zone (`pickup_brass_casing()`), supporting forensic cleanup and brass reclamation in Harare.
- **Suppressor Mount Hook:** `Muzzle_Socket/SuppressorMountHook` with `attach_suppressor()` / `detach_suppressor()` reducing noise radius from `42.0m` to `11.5m`.
- **Zero Gun Shops:** Enforced in both `wpn01_cz75_controller.gd` (`GUN_SHOP_PURCHASABLE = false`, `UNLOCK_MISSION_ID = "M04"`) and `data/weapons/wpn01_cz75.json`.

## Staged Files
All outputs are staged under `/working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d/intermediate/batch3_staged/WPN-01/`:
- `assets/blender/weapons/wpn01_cz75/build_wpn01_cz75_pbr.py`
- `assets/models/weapons/wpn01_cz75_pbr.glb`
- `assets/renders/wpn01/preview_wpn01_cz75.png`
- `scenes/weapons/wpn01_cz75.tscn`
- `scripts/weapons/wpn01_cz75_controller.gd`
- `data/weapons/wpn01_cz75.json`
- `tests/test_wpn01_cz75.gd`
- `HANDOFFS/WPN01_CZ75.md`

## PBR & Blender Render Configuration
- **Blender:** 3.4.1 CPU Cycles (`blender -b -t 2`)
- **Settings:** `world.cycles.sampling_method = "MANUAL"`, `sample_map_resolution = 128`, `use_denoising = False`, `samples = 16`, `960x540`
- **Poly Haven CC0 1K Textures:**
  - `blue_metal_plate` (`Diffuse`, `Rough`, `nor_gl`) — worn blued steel slide/frame with Pointiness + noise edge-wear mask
  - `american_walnut_veneer` (`Diffuse`, `Rough`, `nor_gl`) — oiled Turkish walnut grip panels with crossed 45° diamond-checkering bump
- **Godot 4.3 Export:** `export_yup=True` converts native Blender `+Y forward / +Z up` to Godot `-Z forward / +Y up`; all 20 mesh primitives verified non-empty during glTF 2.0 export.

## Verification
- `preview_wpn01_cz75.png` visually inspected via `view_file`: confirmed authentic CZ-75 silhouette, internal slide rails, blued-steel wear highlights, checkered walnut grips, 12-rd magazine with top 9mm FMJ round, and 4 spent 9x19mm brass casings.
- `data/weapons/wpn01_cz75.json` syntax-checked via Python `json.load`.
- `wpn01_cz75_controller.gd` and `test_wpn01_cz75.gd` verified for strict GDScript 4.3 typing and zero gun-shop references.
