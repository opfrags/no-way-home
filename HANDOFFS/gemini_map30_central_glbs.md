# Handoff to Toji — MAP-30 Central Harare Landmarks (Draft PR #40)

- **Owner / Lane:** `gemini` (`MAP-30` — Export/Import pipeline + 3 disjoint Central Harare Landmark Art pairs)
- **Branch / PR:** `agent/gemini/MAP-30-central-glbs` -> Draft PR #40 (`https://github.com/opfrags/no-way-home/pull/40`) — **kept as Draft; do NOT merge early**
- **Checked Baseline Commits:**
  - `main`: `cbc4cf7999024e4a01833ff45833513c0fe949d5`
  - Draft PR #30 (`agent/toji/MAP-RUNTIME-REVIEW`): `79c9c6868092e03192ea0fba2208b588ea849bf8`
  - Superseded PR #40 head: `7cdc24a62d63a306c6e59e583b81d43d93497437` (failed Godot 4.3 import due to `KHR_mesh_quantization`)

## 1. Root Cause Fixed (Lane 1: Export / Import)
- Previous PR #40 commits required `KHR_mesh_quantization`, causing Godot 4.3 (`4.3.stable.official.77dcf97d8`) to fail import on all 6 Central Harare `.glb`s (`_parse_gltf_extensions: required extension 'KHR_mesh_quantization' is not supported`).
- Added `tools/validate_glb_godot43.py`: enforces pure-core glTF 2.0 (`extensionsRequired: []`, `extensionsUsed: []`, `FLOAT32` `5126` `POSITION`/`NORMAL`/`TEXCOORD_0`, `UNSIGNED_SHORT`/`UNSIGNED_INT` indices, 4-byte aligned bufferViews, embedded JPEG albedo + PNG normal/ORM at 256px) and refuses to strip flags from quantized data.
- Validated `rbz_tower.glb` end-to-end in Godot 4.3 first before applying the recipe to the remaining 5 landmarks.

## 2. Rebuilt Central Harare Assets & Measured Dimensions (Lane 2: 3 Disjoint Art Pairs)

| Asset | Commit SHA | Godot 4.3 AABB (X x Y x Z m) | Tris | Size | Mats / Missing / Tex Slots | Extensions |
|---|---|---|---:|---:|---:|---|
| `assets/blender/central_harare/rbz_tower.glb` | `e8ac8869a32e63b496b3e1eb0100e6e58567bd75` | `76.00 x 122.09 x 62.70` | 21,842 | 3.07 MB | 20 / 0 / 40 | `[]` |
| `assets/blender/central_harare/joina_city_tower.glb` | `4dda573f9fffd89b6ed38df336eb933e16a48a5e` | `88.00 x 111.99 x 68.60` | 25,922 | 2.86 MB | 20 / 0 / 40 | `[]` |
| `assets/blender/central_harare/africa_unity_square_fountain.glb` | `11f857dcafd9a7e9a6b0c2aac34079efa78b8032` | `35.00 x 7.80 x 35.00` | 21,692 | 2.94 MB | 13 / 0 / 26 | `[]` |
| `assets/blender/central_harare/first_street_mall_canopy.glb` | `2e21051719e0b992570f320c58dd377881bfcb3f` | `21.79 x 10.10 x 51.00` | 29,644 | 3.03 MB | 12 / 0 / 24 | `[]` |
| `assets/blender/central_harare/eastgate_biomimetic_centre.glb` | `c8e6f92d8371e976dd4041507f2b2f9b46a1bae3` | `83.60 x 38.92 x 62.00` | 25,946 | 3.02 MB | 18 / 0 / 36 | `[]` |
| `assets/blender/central_harare/fourth_street_kombi_rank.glb` | `055201b335373a477cb93f354911e7f85a9b6b8f` | `57.61 x 14.50 x 38.06` | 26,226 | 2.91 MB | 29 / 0 / 58 | `[]` |

### Visual Realism Upgrades (Verified Against Harare Photos)
- **ACES Filmic PBR calibration:** Removed blown-out white granite/concrete, flat cyan glazing, and neon purple/primary-color overrides across all 6 assets.
- **Organic foliage:** Replaced faceted cylinder/pyramid Jacaranda trees with organic multi-cluster ellipsoid foliage canopies and forked bark trunks.
- **Zero toy vehicles:** Confirmed zero static low-poly vehicles in `fourth_street_kombi_rank.glb` (vehicles remain Phase 2 `SYS-02`).
- **Sources & Licenses:** 100% original procedural Python/PIL PBR geometry & textures authored for this repository (zero third-party assets). Architectural proportions cross-checked against public Wikimedia Commons / Harare architectural references (RBZ Tower, Joina City, Eastgate Centre, Africa Unity Square, First Street Mall, Fourth Street Terminus).

## 3. Real Godot 4.3 Test Results (`4.3.stable.official.77dcf97d8`)
Tested in a fresh checkout of `pr30` (`79c9c686`) with all 6 rebuilt `.glb`s dropped into `assets/blender/central_harare/`:
- `Godot_v4.3-stable_linux.x86_64 --headless --path . --import` -> **Exit 0, 0 GLB/GLTF errors, 0 missing materials, 0 missing textures**
- `Godot_v4.3-stable_linux.x86_64 --headless --path . res://tests/core_tests.tscn` -> **42 checks, 0 failures**
- `Godot_v4.3-stable_linux.x86_64 --headless --path . res://tests/zone_smoke_tests.tscn` -> **539 checks, 8 failures** (531/539 passed; zero regressions introduced — only the 8 pre-existing `MAP-28` entrance failures remain)
- In-engine Godot 4.3 eye-level (`y = 1.7 m`) and overview screenshots captured via OpenGL3/Mesa (`1280x720`) and inspected for all 6 landmarks.

## 4. What Is Still on HOLD & Next Concrete Fix
- **PR #40 remains Draft** until:
  1. Branch is synced with `main` + PR #30 runtime candidate once Toji clears `MAP-28` (all 8 entrance checks on `MAP-34`/`MAP-35`/`MAP-36`).
  2. Terrain/building elevation alignment (`MAP-29`/`MAP-31`–`MAP-33`, owned by `toji`/`map_terrain`/`map_roads`/`map_buildings`) verifies exact in-scene road seams and relief Y-anchors in Central Harare.
  3. PRs #31 and #33 remain parked (Phase 2/3, out of scope for Phase 1 release).
