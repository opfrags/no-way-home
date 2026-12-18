# LOC-06 — West High Density (`ZoneRoot_WestHighDensity`) Handoff

**Agent:** `LOC06-A3`  
**Date:** `2026-12-18`  
**District:** KwaMereki (Warren Park D) open-air gochi-gochi butcheries & braai drums, Highfield (Machipisa) 1950s–60s council homes, Mdhara Chibwe's yard (`VEH-07` 1978 Peugeot 504 anchor)  
**Missions Supported:** `M07` (Gochi-Gochi Wiretap), `M21` (The Chikwanda Tape), `M29` (Highfield Rally Prep), `E05` (Ending 5 — Community Shield), `S01_01` (Echoes of the Bush Part 1), `S02_01` & `S02_04` (KwaMereki Nights Parts 1 & 4)

## Deliverables Created

### 1. Godot 4.3 Scenes (`scenes/world/zones/west_high_density_loc06/`)
- `zone_root_west_high_density.tscn` — Root `ZoneRoot_WestHighDensity` mounting all 3 precincts under `PrecinctSockets`, `WestHighDensityFillerStripper`, `WestHighDensityNavMesh`, and `MissionSockets`.
- `kwamereki_gochigochi_precinct.tscn` — Mounts `res://assets/models/west_high_density_loc06/kwamereki_gochigochi_pbr.glb`, 3 braai drum colliders + `KwaMerekiBraaiAmbience` ember lights, `WiretapAcousticCoverArea`, 3 ZESA plaza lights, and `M07`/`S02_01`/`S02_04` mission sockets.
- `highfield_machipisa_precinct.tscn` — Mounts `res://assets/models/west_high_density_loc06/highfield_machipisa_pbr.glb` (optional until delivered), council-home block colliders, 3 ZESA streetlamps, and `M21`/`M29`/`E05` mission sockets.
- `mdhara_chibwe_yard_precinct.tscn` — Mounts `res://assets/models/west_high_density_loc06/mdhara_chibwe_yard_pbr.glb` (optional until delivered), cottage & durawall colliders, clean `VEH07_Peugeot504_Anchor` (`ChibweYardVehicleAnchor` — zero low-poly car placeholders), 2 ZESA yard lights, and `S01_01` mission socket.

### 2. GDScript Controllers (`scripts/world/west_high_density_loc06/`)
- `west_high_density_zone_controller.gd` (`WestHighDensityZoneController`) — Loads `loc06_west_high_density_manifest.json`, runs filler stripping, toggles `west_high_density_zesa_lights` on ZESA state changes, notifies `KwaMerekiBraaiAmbience`, and exposes mission/ambience/vehicle-anchor accessors.
- `kwamereki_braai_ambience.gd` (`KwaMerekiBraaiAmbience`) — Drives persistent charcoal braai ember flicker across ZESA blackouts and reports `72.0 dB` (powered) / `69.0 dB` (blackout) acoustic noise floor for `M07` wiretap cover.
- `chibwe_yard_vehicle_anchor.gd` (`ChibweYardVehicleAnchor`) — Clean `Marker3D` anchor for `VEH-07` (`1978 Peugeot 504`), strictly enforcing `allow_low_poly_placeholder = false` and mounting verified `.tscn`/`.glb` assets when delivered.
- `west_high_density_filler_stripper.gd` (`WestHighDensityFillerStripper`) — Strips in-bounds placeholder/greybox meshes while preserving `pbr_landmark`, `loc06_mounted`, and `loc06_zone_root`.
- `west_high_density_optional_glb_mount.gd` (`WestHighDensityOptionalGlbMount`) — Resilient GLB mounter (`ResourceLoader` + `GLTFDocument` fallback).

### 3. Manifest, Tests & Reference Brief
- `data/zones/loc06_west_high_density_manifest.json`
- `tests/test_loc06_west_high_density.gd`
- `assets/references/LOC-06/references.md`

## Verify
```bash
godot --headless --path . --script res://tests/test_loc06_west_high_density.gd  # LOC06_WEST_HIGH_DENSITY_TEST_OK
```
