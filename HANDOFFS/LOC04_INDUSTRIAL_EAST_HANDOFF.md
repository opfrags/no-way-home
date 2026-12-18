# LOC-04 — Industrial East (`ZoneRoot_IndustrialEast`) Handoff (`LOC04-A3`)

**Date:** 2026-12-18  
**Agent:** `LOC04-A3` (Godot 4.3 Scenes, Gameplay/Zone Controllers, Manifest & Unit Tests)  
**Zone Root:** `ZoneRoot_IndustrialEast` (`scenes/world/zones/industrial_east_loc04/zone_root_industrial_east.tscn`)  
**Precincts:** Graniteside Industrial Yards, Bheki's Foundry & Lathe Shop Interior, Msasa Fuel Depot — Bay 2 Gantry  
**Missions Supported:** `M03`, `M04`, `M10`, `M12`, `M24`, `M29`, `S05_01`, `S05_02`, `S05_03`, `S05_04`  
**Hero Anchors:** `VEH-05` (10,000L Diesel Bowser at Msasa Bay 2), `WPN-04` (Bheki's Finite Suppressors: Mk. I 4-shot / Mk. II 10-shot)

## Deliverables Created

### 1. Godot 4.3 Scenes (`scenes/world/zones/industrial_east_loc04/`)
- **`zone_root_industrial_east.tscn`**: Master `ZoneRoot_IndustrialEast` (`Node3D`, groups `loc04_zone_root`, `zesa_grid_listener`, `harare_streetlights`) mounting `FillerStripper`, `IndustrialEastNavMesh` (`NavigationRegion3D`), and all 3 precinct sub-scenes under `PrecinctSockets`.
- **`graniteside_yards_precinct.tscn`**: Mounts `res://assets/models/industrial_east_loc04/graniteside_bheki_foundry_pbr.glb` via `IndustrialEastOptionalGlbMount`, yard/shell/perimeter static colliders, ZESA yard floodlights, ambience audio, and mission sockets `M03`, `M10`, `M24`, `S05_01`.
- **`bheki_foundry_interior.tscn`**: Interior floor/hearth colliders, `LatheBench` (`BhekiFoundryBench`) with `Wpn04SuppressorSocket` (`Marker3D`), `ForgeGlowLight` (`OmniLight3D`), `ForgeEmbersParticles` (`GPUParticles3D`), `LatheAudio`, ZESA shop lights, and mission sockets `M04`, `S05_02`, `S05_04`.
- **`msasa_fuel_depot_precinct.tscn`**: Mounts `res://assets/models/industrial_east_loc04/msasa_fuel_depot_pbr.glb` via `IndustrialEastOptionalGlbMount`, apron & Bay 2 gantry colliders, `Anchor_VEH05_Bay2Bowser` (`Marker3D`), 3 interactive Bay 2 sabotagable valves (`Bay2Valve_NorthManifold`, `Bay2Valve_CenterGantry`, `Bay2Valve_SouthReturn`) with hazard beacons & pressure-hiss audio, ZESA gantry floodlights, and mission sockets `M12`, `M29`, `S05_03`.

### 2. GDScript Controllers (`scripts/world/industrial_east_loc04/`)
- **`industrial_east_zone_controller.gd`** (`IndustrialEastZoneController`): Coordinates the 3 precincts, loads `loc04_industrial_east_manifest.json`, runs `IndustrialEastFillerStripper`, implements SYS-02 ZESA hooks (`on_zesa_grid_state_changed`, `set_grid_powered`, `set_district_power`), aggregates all 3 Msasa Bay 2 valves (`depot_hazard_alarm_changed`, `bay2_sabotage_completed`), and exposes lookup helpers for mission sockets, `VEH-05`, `BhekiFoundryBench`, and acoustic noise floors.
- **`bheki_foundry_bench.gd`** (`BhekiFoundryBench`): State machine (`IDLE`, `CRAFTING_MK1`, `MK1_READY`, `CRAFTING_MK2`, `MK2_READY`) for `WPN-04` Mk. I Oil-Filter (4-shot, works off-grid during ZESA blackout) and Mk. II Machined Monocore (10-shot, requires ZESA power for electric lathe), with coal-forge glow & ember control that stays lit during blackouts.
- **`msasa_fuel_valve_sabotage.gd`** (`MsasaFuelValveSabotage`): State machine (`SEALED`, `TAMPERING`, `SABOTAGED`, `VENTED`) with manifold pressure drop (`6.4 -> 1.8 -> 0.0 bar`), red `HazardBeaconLight` activation, `PressureHissAudio`, and `hazard_alarm_triggered` signal emission.
- **`industrial_east_filler_stripper.gd`** (`IndustrialEastFillerStripper`): Removes legacy greybox/placeholder blockouts within `industrial_east_bounds` while protecting `pbr_landmark`, `loc04_mounted`, and `loc04_zone_root` nodes.
- **`industrial_east_optional_glb_mount.gd`** (`IndustrialEastOptionalGlbMount`): Resilient GLB mounter using `ResourceLoader` when imported and `GLTFDocument` fallback in headless/unimported runs.

### 3. Data Manifest & Unit Tests
- **`data/zones/loc04_industrial_east_manifest.json`**: Canonical manifest with precinct offsets, all 10 mission anchors (`M03`, `M04`, `M10`, `M12`, `M24`, `M29`, `S05_01`–`S05_04`), `VEH-05` & `WPN-04` anchors, `zesa_industrial_feeder` schedule & 12s/90s standby genset hook, and 3 Harare industrial acoustic zones.
- **`tests/test_loc04_industrial_east.gd`**: Headless `SceneTree` test (`godot --headless --path . --script res://tests/test_loc04_industrial_east.gd`) verifying scene instantiation, controller wiring, all 10 mission sockets, `VEH-05` & `WPN-04` anchors, ZESA industrial feeder behavior, Bheki bench Mk.I/Mk.II transitions, 3-valve sabotage + hazard alarm + completion signals, and zero filler nodes + runtime stripping.

## Validation Results
- **Godot Headless CLI:** Not installed in this VM (`godot` / `godot4` absent).
- **Python Structural & Cross-Reference Validator:** **PASSED** (`388` `.tscn`/manifest checks + `97` GDScript syntax, symbol-table, preload, and world-space coordinate checks = **485 checks, 0 failures**).
  - Verified exact `load_steps`, unique resource IDs, valid parent paths, valid relative `NodePath`s, zero primitive `MeshInstance3D` placeholders, all 10 mission sockets matching manifest coordinates, 3 Msasa Bay 2 valves, `VEH-05` and `WPN-04` anchors, and zero Godot 3 deprecated syntax.

## Integration Notes for Sibling LOC-04 Asset Agents
- Drop PBR GLBs at:
  - `res://assets/models/industrial_east_loc04/graniteside_bheki_foundry_pbr.glb`
  - `res://assets/models/industrial_east_loc04/msasa_fuel_depot_pbr.glb`
- Both mount automatically on `_ready()` via `IndustrialEastOptionalGlbMount` and inherit `loc04_mounted` + `pbr_landmark` protection from `IndustrialEastFillerStripper`.
- Git/GitHub untouched per task lock instructions.
