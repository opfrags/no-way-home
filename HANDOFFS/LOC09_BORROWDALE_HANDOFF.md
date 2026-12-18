# LOC-09 Handoff — Borrowdale Village & Borrowdale Brooke District (`ZoneRoot_Borrowdale`)

- **Task ID:** `LOC-09`
- **District Root:** `ZoneRoot_Borrowdale` (`scenes/world/zones/borrowdale_loc09/zone_root_borrowdale.tscn`)
- **Engine Contract:** Godot 4.3 Forward+, strict static typing, `NodePath` exports + `get_node_or_null()`, HarareGeo (`1 unit = 1 m`, `+X` East, `-Z` North, `+Y` Up, ground `y = 0`, Borrowdale reference origin `(4058.8, 0.0, -7707.0)`).
- **Setting Lock:** 100% Harare, Zimbabwe; zero gun shops; zero static toy cars (empty `Marker3D` vehicle anchors for `VEH-06` / `VEH-07`); 4-Tier Shadow Heat; exact `12.0 s` ZESA ATS switchover blind spot & `90.0 s` contaminated diesel sabotage window (`SYS-02` `ZesaGridController` compatible).
- **Supported Missions:** `M06`, `M17`, `M23`, `M32`, `E02` (`14` mission sockets across Borrowdale Village Courtyard, The Cellar Wine Bar & Terrace, Borrowdale Brooke Gatehouse, and Board Fortress Mansion & Executive Boardroom).

---

## 1. Blender 4.3 PBR Assets (`assets/blender/borrowdale_loc09/` -> `assets/models/borrowdale_loc09/`)

All 4 GLBs were authored in Blender 4.3.2 using repo Harare PBR textures (`facades/brick_terracotta`, `facades/sandstone`, `facades/modern_concrete`, `facades/roof_concrete`, `harare_sidewalk_slabs/plaza_*`, `kerb_stone`, `grass_highveld`, `asphalt_harare`) plus pure-NumPy procedural terracotta barrel tiles, herringbone oak/walnut/cedar timber, black granite, printed architectural signage, Boardroom tactical displays, crystal-clear glass, and alpha-cutout compound leaf-card Msasa & Royal Palm foliage (**zero** low-poly boxes, **zero** sphere/cone trees, **zero** static cars). Every `.glb` is strictly `<= 2.5 MB` with `0` missing materials:

| Asset (`.glb`) | Size | Meshes | Triangles | Missing Mats | Key Architectural Features |
| :--- | :---: | :---: | :---: | :---: | :--- |
| `borrowdale_village_courtyard.glb` | **1.40 MB** (`1,472,684 B`) | 174 | 7,700 | `0` | Sam Levy's Village red-brick & cream Cape-Dutch gables, clock-tower dial & `SAM LEVY'S VILLAGE` fascia, terracotta barrel-tile roofs, timber pergola colonnade, multi-pane retail shopfronts (`VILLAGE VINTNERS`, `BORROWDALE BOOKS`, `HIGHVELD GALLERY`), cobbled plaza, 2-tier octagonal stone fountain, wrought-iron lamps, teak benches, Royal Palms & leaf-card Msasa trees. |
| `borrowdale_wine_bar_interior.glb` | **1.45 MB** (`1,521,104 B`) | 355 | 11,864 | `0` | Walkable open-doorway upscale Wine Bar & Terrace (`THE CELLAR WINE BAR`): 3.4m wide south archway + 1.65m rear service exit, herringbone oak floor, fluted brass & black granite bar counter, 4-tier backlit wine bottle wall, oxblood-leather booths, suspended opal pendant globes, crystal-clear windows, outdoor terrace tables with parasols & wrought-iron balustrade. |
| `borrowdale_brooke_gatehouse.glb` | **1.25 MB** (`1,309,160 B`) | 124 | 4,404 | `0` | Borrowdale Brooke Golf Estate checkpoint: dressed sandstone & dark slate entry pylons with `BORROWDALE BROOKE / GOLF ESTATE - PRIVATE` crests, terracotta-roofed central guardhouse pavilion with wrap-around security glazing & CCTV monitor, hinged `BoomArm_Inbound` & `BoomArm_Outbound` barrier arms, biometric pedestals, palisade + multi-strand electric fence, CCTV masts, fairway turf, Royal Palms & Msasa trees. |
| `board_fortress_mansion.glb` | **1.32 MB** (`1,385,432 B`) | 149 | 6,052 | `0` | Walkable cantilevered concrete/slate/cedar/glass Board Fortress Mansion: 3.8m open portico foyer with floating timber stair, 3.4m open passage into Executive Boardroom & War-Room (`7.2m` walnut/steel table, 10 leather chairs, 3 glowing tactical monitors for `M32`/`E02`), open east doorway to 500kVA backup diesel genset & ATS bay, rooftop solar array, infinity pool deck, CCTV brackets, stainless bollards & Msasa trees. |

### Cycles AgX Visual Previews (960×540, 24 samples, OpenImageDenoise, visually inspected)
- `/home/sprite/.gemini/antigravity-cli/brain/a006c5c9-31b0-480e-abe7-5279544c35f0/scratch/loc09_previews/01_borrowdale_village_winebar.png`
- `/home/sprite/.gemini/antigravity-cli/brain/a006c5c9-31b0-480e-abe7-5279544c35f0/scratch/loc09_previews/02_borrowdale_brooke_fortress.png`

### Headless Reproducibility Commands
```bash
BLENDER="LD_LIBRARY_PATH=/tmp/blender_libs/usr/lib/x86_64-linux-gnu:/tmp/blender_libs/lib/x86_64-linux-gnu /tmp/blender43/blender --background --python-exit-code 1 --python"
$BLENDER assets/blender/borrowdale_loc09/build_borrowdale_village_courtyard_pbr.py
$BLENDER assets/blender/borrowdale_loc09/build_borrowdale_wine_bar_pbr.py
$BLENDER assets/blender/borrowdale_loc09/build_borrowdale_brooke_gatehouse_pbr.py
$BLENDER assets/blender/borrowdale_loc09/build_board_fortress_mansion_pbr.py
$BLENDER assets/blender/borrowdale_loc09/render_loc09_previews.py
```

---

## 2. Delivered Godot 4.3 Scenes, Scripts & Data Manifests

### Scenes (`scenes/world/zones/borrowdale_loc09/`)
- `zone_root_borrowdale.tscn` — Master district root (`ZoneRoot_Borrowdale`) mounting all 4 precincts, ZESA grid bridge, Ambience crowd rig, FillerStripper, NavigationRegion3D, and MissionSocketRegistry.
- `borrowdale_village_courtyard.tscn` — Sam Levy's Village courtyard geometry, Layer-1 colliders, 4 ZESA-hooked heritage lamps, and `M06` arrival socket.
- `borrowdale_wine_bar.tscn` — Walkable interior (`3.4m` south archway & `1.65m` rear exit unobstructed), `InteriorWalkableVolume` (`Area3D`), 4 mission interaction sockets (`M06`, `M17`, `M23`), mains + battery inverter emergency lighting.
- `borrowdale_brooke_gatehouse.tscn` — Estate security checkpoint with animated boom-arm colliders, biometric kiosk socket, CCTV/canopy lights, empty `VEH-06`/`VEH-07` `Marker3D` anchors, and `M23`/`M32` sockets.
- `board_fortress_estate.tscn` — Walkable double-height foyer, Executive Boardroom, and east genset service bay (`3.8m` portico, `3.4m` Boardroom portal, `1.85m` service exit unobstructed), `M32`/`E02` Boardroom & War-Room sockets, genset sabotage socket, and empty `VEH-06`/`VEH-07` `Marker3D` anchors.
- `zesa_borrowdale_grid.tscn` — Borrowdale feeder kiosk, Fortress 500kVA backup genset beacon, and Wine Bar wall inverter node wired to `ZesaBorrowdaleBridge`.
- `borrowdale_ambience_crowd_rig.tscn` — 5 spatial `AudioStreamPlayer3D` zones (courtyard fountain, Wine Bar lounge jazz, Brooke gatehouse radio, golf-fairway birds, Fortress genset blackout hum) + 6 crowd patrol `Marker3D` anchors.

### Strictly Typed GDScript (`scripts/world/borrowdale_loc09/`)
- `borrowdale_zone_controller.gd` (`BorrowdaleZoneController`)
- `borrowdale_filler_stripper.gd` (`BorrowdaleFillerStripper`)
- `borrowdale_optional_glb_mount.gd` (`BorrowdaleOptionalGlbMount`)
- `borrowdale_wine_bar_controller.gd` (`BorrowdaleWineBarController`)
- `borrowdale_brooke_gatehouse_controller.gd` (`BorrowdaleBrookeGatehouseController`)
- `board_fortress_controller.gd` (`BoardFortressController`)
- `zesa_borrowdale_bridge.gd` (`ZesaBorrowdaleBridge`)
- `borrowdale_mission_socket_registry.gd` (`BorrowdaleMissionSocketRegistry`)
- `borrowdale_ambience_audio_rig.gd` (`BorrowdaleAmbienceAudioRig`)

### Data JSONs (`data/zones/`)
- `data/zones/loc09_borrowdale_mission_sockets.json` (`14` sockets covering `M06`, `M17`, `M23`, `M32`, `E02` with 4-Tier Shadow Heat & Bench Vision tags)
- `data/zones/loc09_borrowdale_ambience_locomotion.json` (day/evening/blackout acoustic profiles & 4 Harare crowd patrol routes)
- `data/zones/loc09_borrowdale_precincts.json` (precinct manifest, ZESA contract, walkable & vehicle anchor metadata)

---

## 3. Godot 4.3 Headless Verification Receipt

Command:
```bash
~/.local/bin/godot4 --headless --path . --script res://tests/test_loc09_borrowdale.gd
```
Result:
- **107 checks, 0 failures** (`LOC09_BORROWDALE_TEST_OK`, exit code `0`).
- Verified: all 4 `.glb` assets (`<= 2.5 MB`, `0` missing materials in Godot 4.3), all 7 scenes instantiate, all 3 JSONs parse with `zone_id == "LOC-09"`, all 5 missions (`M06`, `M17`, `M23`, `M32`, `E02`) exist in registry & scene, Borrowdale Brooke gatehouse clearance + `78.0°` boom-arm pivot + ZESA blind-spot CCTV bypass + empty `VEH-06`/`VEH-07` anchors, `12.0 s` ATS blind spot & `90.0 s` contaminated diesel sabotage failover + instant `0.0 s` Wine Bar inverter fallback, unobstructed physical doorway clearance + solo & 2-player co-op simultaneous walk-in/walk-out through both Wine Bar and Board Fortress, ambience state transitions, and FillerStripper protection.
