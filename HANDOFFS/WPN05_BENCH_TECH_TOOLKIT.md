# WPN-05 Handoff — Tendai's Bench-Tech & Non-Lethal Toolkit

**Project:** `opfrags/no-way-home` (*No Way Home*, Godot 4.3 Forward+, strict-typed GDScript, 100% Harare, Zimbabwe)  
**Task ID:** `WPN-05`  
**Date:** 2026-12-18  
**Owner Character:** Tendai Moyo  

## Overview

`WPN-05` delivers Tendai's 7-piece bench-tech, non-lethal, electronic-warfare, and generator-sabotage toolkit as a cohesive PBR hero asset laid out on an ESD silicone repair bench mat over a wooden workbench, paired with a strict-typed Godot 4.3 controller, scene, JSON specification, and headless unit tests.

## Toolkit Inventory (7 Hero Props)

| Wheel Index | Tool ID | Display Name | Category | Key Gameplay Parameters |
| :--- | :--- | :--- | :--- | :--- |
| 0 | `micro_soldering_iron` | Micro-Soldering Iron (USB-C) | `bench_tech` | USB-C/battery portable, `350°C`, `8%` drain/use, `1.2s` cooldown |
| 1 | `titanium_spudger` | Titanium Spudger | `bench_tech` | Passive Grade-5 titanium pry/bypass tool, `0.4s` cooldown |
| 2 | `capacitor_taser` | Improvised Capacitor Taser | `non_lethal` | Close-range `1.6m` non-lethal stun (`6.0s`), `25%` drain, `4.5s` cooldown |
| 3 | `rfid_skimmer` | RFID Skimmer | `electronic_warfare` | Badge cloning (`3.2s` base timer, tier-scaled), `12%` drain, `1.5s` cooldown |
| 4 | `induction_cloner` | Induction Cloner | `electronic_warfare` | Dual-band `125 kHz / 13.56 MHz` transponder cloner (`4.0s`), `16%` drain |
| 5 | `hood_emp_coil` | Hood-Mounted EMP Coil | `electronic_warfare` | Magnetic hood-mount coil, `6.5m` EMP pulse radius (`18.0s` disable), `50%` drain, `12.0s` cooldown |
| 6 | `diesel_sabotage_kit` | Diesel Sabotage Kit | `sabotage` | Sugar/water slurry injector + forged fuel-valve wrench; `4.5s` inject -> `90.0s` generator blackout |

## M12 / LOC-08 Integration Hook (*Diesel and Dust*)

The `diesel_sabotage_kit` integrates directly with the Highlands Fortified Solar Mansion (`LOC-08`) mission sockets:
- **Target Socket:** `Socket_M12_GeneratorFuelValve` (60kVA Generator House exterior fuel-intake manifold)
- **Prerequisite States:** `GRID_NORMAL`, `GENSET_60KVA_ONLINE`
- **Transition:** Upon completing the `4.5s` sugar/water injection and fuel-valve wrench sequence, `Wpn05BenchTechController` emits `diesel_sabotage_completed("Socket_M12_GeneratorFuelValve", "SABOTAGED_POWER_CUT_90S", 90.0)` and drives a `90.0s` blackout countdown (`generator_blackout_tick`, `generator_blackout_ended`) matching `M13` (*The Blackout Protocol*) and `M21` (*The Chikwanda Tape*).

## Asset & PBR Pipeline

- **Generator Script:** `assets/blender/weapons/wpn05_bench_tech/build_wpn05_bench_tech_pbr.py`
- **Poly Haven CC0 1K PBR Maps:** `wood_table_001`, `metal_plate_02`, `rusty_metal_02`, `rubber_tiles`, plus `studio_small_08` 1K HDRI (all fetched via `curl --retry 5` with compliant User-Agent).
- **Render Settings:** Cycles CPU (`blender -b -t 2`), `world.cycles.sampling_method = "MANUAL"`, `sample_map_resolution = 128`, `use_denoising = False`, `samples = 16`, `960x540`.
- **GLB Export:** `assets/models/weapons/wpn05_bench_tech_pbr.glb` (`glTF 2.0`, 199 meshes, 28 materials, 12 embedded 1K PBR texture images, 214 nodes).
- **Visual Preview:** `assets/renders/wpn05/preview_wpn05_bench_tech.png` — visually inspected to confirm all 7 props, cables/hoses, electric taser arc, ESD mat trays/ruler, and workshop lighting contrast.

## Staged Files

- `assets/blender/weapons/wpn05_bench_tech/build_wpn05_bench_tech_pbr.py`
- `assets/models/weapons/wpn05_bench_tech_pbr.glb`
- `assets/renders/wpn05/preview_wpn05_bench_tech.png`
- `scenes/weapons/wpn05_bench_tech_kit.tscn`
- `scripts/weapons/wpn05_bench_tech_controller.gd`
- `data/weapons/wpn05_bench_tech.json`
- `tests/test_wpn05_bench_tech.gd`
- `HANDOFFS/WPN05_BENCH_TECH_TOOLKIT.md`

## Verification Checklist

- [x] Blender PBR generator executed cleanly (`blender -b -t 2`) with Poly Haven CC0 1K maps
- [x] GLB binary verified (`glTF v2`, embedded PBR textures, zero export errors)
- [x] `preview_wpn05_bench_tech.png` visually inspected via `view_file`
- [x] `data/weapons/wpn05_bench_tech.json` validated with Python `json.load` (7 tools + M12/LOC-08 hook)
- [x] Strict-typed GDScript controller (`Wpn05BenchTechController`) & headless unit test suite (`tests/test_wpn05_bench_tech.gd`) authored for Godot 4.3 Forward+
