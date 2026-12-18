# VEH-04: Ex-Jap & Burnout Pack (BMW E30 Gusheshe, Toyota Crown/Mark X, Lexus/Altezza) — Handoff

- **Date:** 2026-12-18 (Real Artist-Modeled GLB Mesh Upgrade)
- **Pack ID:** `VEH-04` (`veh04_burnout_pack`)
- **Setting & Events Supported:** Harare street-culture & **Donnybrook Burnouts** skidpad, plus **`S04` street/drift races** — Harare, Zimbabwe
- **Variants Included (Real Artist-Modeled CC-BY-4.0 Meshes):**
  1. `e30_gusheshe` (`BMW_E30_Gusheshe`) — **BMW E30 M3 / 325iS "Gusheshe"** (`4.350 m` L × `1.908 m` W × `1.348 m` H, plate `ABB 3250`, crimson red metallic clearcoat, full interior, quad round headlights, twin kidney grille, basketweave alloys, rear wing)
  2. `mark_x` (`Toyota_MarkX_Drift`) — **Toyota Crown Athlete S210 / Mark X JDM Drift Sedan** (`4.730 m` L × `1.939 m` W × `1.389 m` H, plate `AFJ 4820`, silver/pearl JDM sport bodykit, sculpted grille, multi-projector headlamps, full interior & multi-spoke alloys)
  3. `altezza` (`Toyota_Altezza_Drift`) — **Lexus ES / Altezza Drift Sedan** (`4.500 m` L × `1.898 m` W × `1.328 m` H, plate `AEX 2001`, metallic silver executive-drift sedan, spindle grille, curved glass with full cabin interior, sport alloys)

## 1. Real Harare & Vehicle Research References + CC-BY-4.0 Attributions
Documented in `assets/references/VEH-04/references.md`, grounded against `assets/references/VEH-04/ref_photos/bmw_e30_gusheshe.jpg`, `toyota_mark_x.jpg`, and Harare Donnybrook Burnouts / Gusheshe spinning references.

### Artist Mesh Attributions (CC-BY-4.0)
- **BMW E30 Gusheshe:** `[FREE] BMW M3 E30` by **Martin Trafas** (`https://sketchfab.com/Bexxie`) — `https://sketchfab.com/3d-models/free-bmw-m3-e30-ac3c7013434e403e8faff87948caf422` (`CC-BY-4.0`)
- **Toyota Mark X / Crown Athlete:** `Toyota Crown athlete s210` by **Black Snow** (`https://sketchfab.com/BlackSnow02`) — `https://sketchfab.com/3d-models/toyota-crown-athlete-s210-138a753d04dd4d8f8982d8f5583d212d` (`CC-BY-4.0`)
- **Toyota Altezza / Lexus:** `Lexus ES Hybrid` by **GT Cars** (`https://sketchfab.com/Car2022`) — `https://sketchfab.com/3d-models/lexus-es-hybrid-b4edfa2fd5cc48ada679352215e0105e` (`CC-BY-4.0`)

## 2. Blender 5.0 PBR 3D Asset & Cycles Previews (Real Artist Meshes)
Built via `assets/blender/vehicles/veh04_burnout_pack/build_veh04_burnout_pack.py` in **Blender 5.0.1**. All three artist-modeled GLBs were imported intact (preserving real bodies, grilles, headlights, curved glass, full interiors, and wheels), normalized to real-world length, grounded strictly to `Z = 0.0000`, oriented `+Y` forward side-by-side, fitted with non-mirrored Harare Zimbabwe plates (`ABB 3250`, `AFJ 4820`, `AEX 2001`), and ensured to have **0 untextured materials** by attaching compact `256×256` color-matched packed JPEG PBR maps to any untextured artist material while keeping each car's exact appearance.

| Asset | Size | Nodes / Meshes | Triangles | Materials | Packed Images | Untextured Materials |
| --- | --- | --- | --- | --- | --- | --- |
| `assets/models/vehicles/veh04_burnout_pack_pbr.glb` | 17.16 MB (`17,997,668` B) | 538 / 328 | 388,595 | 92 | 91 | 0 |

### Named GLB Root Nodes
- `VEH04_BurnoutPack_Root`
  - `BMW_E30_Gusheshe` (`Z = [0.0000, 1.3477]`, plate `ABB 3250`)
  - `Toyota_MarkX_Drift` (`Z = [0.0000, 1.3886]`, plate `AFJ 4820`)
  - `Toyota_Altezza_Drift` (`Z = [0.0000, 1.3279]`, plate `AEX 2001`)

### Cycles Preview Renders (1280×720, OpenImageDenoiser ON) & Comparison Board
- `assets/renders/veh04/veh04_burnout_trio_lineup.png` (1280×720, `1,258.9 KB`) — Full trio lineup on donut-scarred Donnybrook tarmac under Harare Physical Sky (`1,490 m` altitude, `AgX - Punchy`): Crown/Mark X (`AFJ 4820`) left, BMW E30 Gusheshe (`ABB 3250`) center, Lexus/Altezza (`AEX 2001`) right.
- `assets/renders/veh04/veh04_e30_gusheshe_closeup.png` (1280×720, `1,223.2 KB`) — Hero 3/4 closeup of the real-mesh BMW E30 Gusheshe on Donnybrook burnout tarmac showcasing crisp bodylines, quad round headlights, twin kidney grilles, clear glass with interior, multi-spoke alloys, rear wing, and `ABB 3250` plate.
- Comparison board & output copies exported to:
  - `/working_dir/c_91e53ae3b5b36bac/artifacts/file_generation/ttl=63d/output/veh04_burnout_trio_lineup.png`
  - `/working_dir/c_91e53ae3b5b36bac/artifacts/file_generation/ttl=63d/output/veh04_e30_gusheshe_closeup.png`
  - `/working_dir/c_91e53ae3b5b36bac/artifacts/file_generation/ttl=63d/output/ref_comparison_VEH04.png` (`1,672.1 KB`)

## 3. Godot 4.3 Architecture & Deliverables
Follows `scripts/vehicles/zim_vehicle_controller.gd` conventions (Blender `+Y` → Godot `-Z` forward, `+X` right/RHD, `+Z` → `+Y` up; `collision_mask = 5` excluding pedestrian layer `2`):

- **Scene:** `scenes/vehicles/veh04_burnout_pack.tscn` (`collision_mask = 5`) — Root `VehicleBody3D` running `Veh04DriftBurnoutController` with `VisualModel` mounting `veh04_burnout_pack_pbr.glb`, 4 dynamic `VehicleWheel3D` nodes, and dual rear volumetric tire-smoke `GPUParticles3D` emitters (`SmokeEmitter_RL`, `SmokeEmitter_RR`).
- **Controller:** `scripts/vehicles/veh04_drift_burnout_controller.gd` — Synced `VARIANT_NODE_MAP` (`Toyota_MarkX_Drift`, `Toyota_Altezza_Drift`, `BMW_E30_Gusheshe`), drift slip-angle physics & Donnybrook burnout state machine.
- **Data Manifest:** `data/vehicles/veh04_burnout_pack.json` — Variant definitions synced 1:1 to GLB parent empties and normalized dimensions.
- **Automated Test:** `tests/test_veh04_burnout_pack.gd` — Headless SceneTree validation suite.

## 4. Verification Status
- **GLB PBR & Size Audit:** Passed — `17.16 MB` (under 18 MB target), `538` nodes, `328` meshes, `388,595` triangles, `92/92` materials textured (`0` untextured), `91` packed JPEG images.
- **Visual Inspection:** `veh04_e30_gusheshe_closeup.png`, `veh04_burnout_trio_lineup.png`, and `ref_comparison_VEH04.png` all visually inspected via `view_file` and verified photorealistic.
- **GitHub Policy:** No `git push` or GitHub modifications performed.
