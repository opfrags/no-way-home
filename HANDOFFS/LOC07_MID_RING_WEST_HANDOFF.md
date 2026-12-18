# LOC-07 Handoff — Mid-Ring West PBR District (`ZoneRoot_MidRingWest`)

- **Task ID**: `LOC-07`
- **Owner**: Subagent 1 (`sprite-antigravity-coordinator` swarm)
- **Date**: `2026-12-18`
- **Engine Contract**: Godot 4.3 Forward+ (`4.3.stable.official.77dcf97d8`), strict static typing, `NodePath` exports + `get_node_or_null()`, HarareGeo (`1 unit = 1 m`, `+X` East, `-Z` North, `+Y` Up, origin `(-17.8292, 31.0522)`).
- **Setting Lock**: 100% Harare, Zimbabwe — Avondale Shopping Centre, Mai Moyo's walkable red-brick garden flat, Second St Ext ex-Jap dealerships (**zero static toy vehicles** — 6 empty `VEH-04`/`VEH-08` vehicle anchor markers), Westgate terracotta arched colonnade & Fountain Court, and Belvedere corner brick arcade. Zero gun shops; 4-Tier Shadow Heat only; exact `12.0 s` ZESA ATS blind spot & `90.0 s` contaminated diesel sabotage window (`SYS-02` `ZesaGridController`).
- **Supported Missions**: `M02`, `M17`, `M25`, `S04_01`, `S04_02`, `S04_03`.

---

## 1. Delivered Assets & File Inventory

### Blender 4.3.2 PBR Generators (`assets/blender/mid_ring_west_loc07/`)
- `assets/blender/mid_ring_west_loc07/loc07_pbr_lib.py` — Shared Blender 4.3 PBR library (cached Harare repo PBR textures `facades/*`, `harare_sidewalk_slabs/`, `kerb_stone/`, `asphalt_harare/`, pure-NumPy 5×7 bitmap signage with `emit_from_albedo`, crystal-clear `shopfront_glass`, pure-NumPy alpha-cutout leaf-card Jacaranda & Bougainvillea foliage, O(1) beveled trim/arches/pitched roofs, Cycles AgX preview renderer).
- `assets/blender/mid_ring_west_loc07/build_avondale_shopping_arcade_pbr.py`
- `assets/blender/mid_ring_west_loc07/build_mai_moyo_garden_flat_pbr.py`
- `assets/blender/mid_ring_west_loc07/build_second_st_dealership_yard_pbr.py`
- `assets/blender/mid_ring_west_loc07/build_westgate_belvedere_plaza_pbr.py`

### Exported PBR GLB Models (`assets/models/mid_ring_west_loc07/`, every file strictly `<= 2.5 MB`, `0` missing materials)
| GLB Asset | Size | Triangles | Meshes | Highlights |
| :--- | ---: | ---: | ---: | :--- |
| `avondale_shopping_arcade.glb` | **0.964 MB** (`1,011,136 B`) | `11,834` | `39` | Pitched terracotta roofs, brick colonnade piers, 4 clear multi-pane shopfronts with furnished interiors & backlit Harare signs, rooftop flea market stalls w/ Shona sculptures, Clock Pavilion plaza, timber pergola w/ bougainvillea & 2 leaf-card Jacarandas |
| `mai_moyo_garden_flat.glb` | **0.478 MB** (`501,596 B`) | `5,216` | `33` | Walkable open-doorway (`1.70 m` clear width) red-brick Harare cottage w/ burglar-barred cottage-pane windows, shaded veranda, cozy lounge sofa/rug/coffee table/tea set/TV/framed `AVONDALE 1994` photos, open-plan granite kitchen, wall-mounted `5kVA SOLAR` inverter + LiFePO4 bank & emergency LED battens |
| `second_st_dealership_yard.glb` | **0.332 MB** (`348,184 B`) | `3,234` | `37` | Cantilevered galvanized steel HDPE shade-cloth canopy bays, 6 empty brushed-concrete display plinths w/ wheel chocks (**0 static toy vehicles**), crystal-clear glass showroom sales office w/ desks, backlit signage & totem pylon, fluttering pennant bunting lines, perimeter fence & yard floodlights |
| `westgate_belvedere_plaza.glb` | **0.633 MB** (`663,344 B`) | `7,016` | `19` | Mediterranean ochre stucco semicircular arched colonnade & Juliet balconies, octagonal tiered Fountain Court w/ water basin, Belvedere red-brick corner arcade wing, crisp signage & leaf-card courtyard Jacarandas |

### Cycles AgX Visual Previews (960×540, 24 samples, OpenImageDenoise — Inspected)
- `/home/sprite/.gemini/antigravity-cli/brain/a006c5c9-31b0-480e-abe7-5279544c35f0/scratch/loc07_previews/01_avondale_arcade.png`
- `/home/sprite/.gemini/antigravity-cli/brain/a006c5c9-31b0-480e-abe7-5279544c35f0/scratch/loc07_previews/02_mai_moyo_interior.png`

### Godot 4.3 Forward+ Scenes (`scenes/world/zones/mid_ring_west_loc07/`)
- `zone_root_mid_ring_west.tscn` (`ZoneRoot_MidRingWest`)
- `avondale_shopping_centre.tscn`
- `mai_moyo_garden_flat.tscn`
- `second_st_dealerships.tscn`
- `westgate_belvedere.tscn`
- `zesa_mid_ring_west_grid.tscn`
- `mid_ring_west_ambience_crowd_rig.tscn`

### Strictly Typed GDScript Controllers (`scripts/world/mid_ring_west_loc07/`)
- `mid_ring_west_zone_controller.gd` (`MidRingWestZoneController`)
- `mid_ring_west_glb_mount.gd` (`MidRingWestGlbMount`)
- `mid_ring_west_filler_stripper.gd` (`MidRingWestFillerStripper`)
- `mid_ring_west_mission_socket_registry.gd` (`MidRingWestMissionSocketRegistry`)
- `mai_moyo_garden_flat_controller.gd` (`MaiMoyoGardenFlatController`)
- `zesa_mid_ring_west_bridge.gd` (`ZesaMidRingWestBridge`)
- `mid_ring_west_ambience_audio_rig.gd` (`MidRingWestAmbienceAudioRig`)

### Data JSONs (`data/zones/`)
- `data/zones/loc07_mid_ring_west_precincts.json`
- `data/zones/loc07_mid_ring_west_mission_sockets.json`
- `data/zones/loc07_mid_ring_west_ambience_locomotion.json`

### Automated Test Suite (`tests/`)
- `tests/test_loc07_mid_ring_west.gd`

---

## 2. Verification Results (Godot `4.3.stable.official.77dcf97d8`)

Command:
```bash
~/.local/bin/godot4 --headless --path . --script res://tests/test_loc07_mid_ring_west.gd
```

Result:
- **`LOC-07 Summary: 96 checks, 0 failures`** (`LOC07_MID_RING_WEST_TEST_OK`, exit code `0`)
- Verified:
  - All 4 `.glb` models strictly `<= 2.5 MB`, parse cleanly via `GLTFDocument`, and have `0` missing materials.
  - All 7 scenes load & instantiate cleanly; `ZoneRoot_MidRingWest` wires all controllers & precinct manifest (`zone_id == LOC-07`).
  - All 6 missions (`M02`, `M17`, `M25`, `S04_01`, `S04_02`, `S04_03`) verified in both `MidRingWestMissionSocketRegistry` and scene `Marker3D` sockets + Bench Vision tags.
  - `SecondStDealerships` exposes 6 empty `VEH-04`/`VEH-08` anchor markers and `0` static vehicle meshes.
  - `ZesaMidRingWestBridge` (`zesa_grid_controllers`) integrates with `SYS-02` `ZesaGridController`: `12.0 s` ATS blind spot -> standby genset online, `90.0 s` contaminated diesel sabotage blackout, instant `0.0 s` Mai Moyo hybrid inverter emergency lamp fallback (`mains` -> `inverter` -> `candle`), and `MidRingWestAmbienceAudioRig` `ZESA_BLACKOUT` shift.
  - `MidRingWestFillerStripper` removes in-bounds placeholders while protecting `ZoneRoot_MidRingWest` and `pbr_landmark`/`loc07_mounted` subtrees.
  - Real physics `CharacterBody3D` solo + 2-player co-op walk-in and walk-out through Mai Moyo's open garden flat doorway (`occupants: 0 -> 1 -> 2 -> 0`, `is_on_floor = true`) while solid red-brick perimeter walls block clipping (`stopped at z = 3.88`).
