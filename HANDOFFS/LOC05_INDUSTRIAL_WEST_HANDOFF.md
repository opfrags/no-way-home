# LOC-05 — Industrial West (`ZoneRoot_IndustrialWest`) Handoff

**Agent:** `LOC05-A3`  
**Date:** `2026-12-18`  
**District:** Southerton / Workington yards (Lytton Rd), Workington ZESA 132kV Substation & Turbine Hall, NRZ Goods Rail Sidings  
**Missions Supported:** `M09` (Ex-Jap Express), `M12` (Diesel and Dust), `M13` (The Blackout Protocol), `M24` (Act IV Siding Extraction), `S05_02` (Bheki's Iron Part 2)

## Deliverables Created

### 1. Godot 4.3 Scenes (`scenes/world/zones/industrial_west_loc05/`)
- `zone_root_industrial_west.tscn` — Master `ZoneRoot_IndustrialWest` mounting all 3 precincts under `PrecinctSockets`, `IndustrialWestFillerStripper`, `IndustrialWestNavMesh`, and `MissionSockets`.
- `workington_zesa_substation_precinct.tscn` — Mounts `res://assets/models/industrial_west_loc05/workington_zesa_substation_pbr.glb` via `IndustrialWestOptionalGlbMount`, 3 HV 132kV transformer bays (`TransformerBay_01..03`), `WorkingtonSubstationSwitchgear` + `SabotageBreakerPanel` + `ArcFlashLight`, 4 ZESA yard floodlights, and `M12`/`M13` mission sockets.
- `southerton_lytton_yards_precinct.tscn` — Mounts `res://assets/models/industrial_west_loc05/southerton_lytton_rail_pbr.glb` via `IndustrialWestOptionalGlbMount`, Lytton Rd north/south yard gates, 3 loading dock sockets (`DockBay_01..03`), 4 ZESA yard/dock lights, and `M09`/`S05_02` mission sockets.
- `nrz_rail_sidings_corridor.tscn` — Goods siding ballast & parked freight wagon cover colliders, `NrzRailSwitchLever` (`RailSidingSwitchController`), `StealthEscapeCorridorTrigger`, 2 siding mast lights, and `M24` mission socket.

### 2. GDScript Controllers (`scripts/world/industrial_west_loc05/`)
- `industrial_west_zone_controller.gd` (`IndustrialWestZoneController`) — Loads `loc05_industrial_west_manifest.json`, runs `IndustrialWestFillerStripper`, toggles `industrial_west_zesa_lights` on grid state changes (`zesa_grid_listener` + `zesa_power_consumer`), binds rail switch signals, and exposes `find_mission_socket_marker()`, `get_substation_switchgear()`, and `get_rail_siding_switch()`.
- `workington_substation_switchgear.gd` (`WorkingtonSubstationSwitchgear`) — Registered in `zesa_grid_controllers`, `loc05_substation_switchgear`, and `zesa_grid_listener`. Implements `trip_feeder()`, `trigger_arc_flash()` (high-energy cyan-white burst with decay flicker), `trigger_blackout_cascade(mission_id, duration_seconds)` for M12/M13 propagation to `zesa_grid_controller` and peer `zesa_grid_controllers` (`industrial_west`, `cbd`, `highlands`), plus `trigger_zesa_load_shed()` and `restore_zesa_grid()` bridge methods.
- `rail_siding_switch_controller.gd` (`RailSidingSwitchController`) — Tracks `MAIN_LINE` / `SIDING_SPUR` enum state, rotates `SwitchLeverPivot`, updates `SwitchSignalLamp` color (green/amber), respects `locked`, and emits `siding_switch_state_changed(new_state, previous_state, actor_id)`.
- `industrial_west_filler_stripper.gd` (`IndustrialWestFillerStripper`) — Strips legacy placeholder/greybox meshes inside `industrial_west_bounds` while preserving `pbr_landmark`, `loc05_mounted`, and `loc05_zone_root`.
- `industrial_west_optional_glb_mount.gd` (`IndustrialWestOptionalGlbMount`) — Resilient GLB loader (`ResourceLoader` with `GLTFDocument` fallback) so scenes load cleanly before and after PBR `.glb` asset drops.

### 3. Data Manifest & Tests
- `data/zones/loc05_industrial_west_manifest.json` — Canonical manifest of LOC-05 bounds, precinct offsets/GLBs, ZESA substation cascade config, NRZ rail switch config, and all 5 mission sockets (`M09`, `M12`, `M13`, `M24`, `S05_02`).
- `tests/test_loc05_industrial_west.gd` — Headless `SceneTree` unit & smoke test verifying scene loading, manifest & marker parity, switchgear feeder trip / arc flash / M13 cascade bridge, rail switch transitions & lock guard, and filler stripper behavior.

## Integration & Verification Notes
- **PBR GLB Dependencies:** `workington_zesa_substation_precinct.tscn` and `southerton_lytton_yards_precinct.tscn` expect `res://assets/models/industrial_west_loc05/workington_zesa_substation_pbr.glb` and `res://assets/models/industrial_west_loc05/southerton_lytton_rail_pbr.glb` from the Blender PBR asset agents; `IndustrialWestOptionalGlbMount` ensures headless/early runs never fail if a GLB is absent.
- **SYS-02 ZESA Grid Bridge:** `WorkingtonSubstationSwitchgear` conforms to `scripts/systems/zesa_grid_controller.gd` (`zesa_grid_controllers` group: `trigger_zesa_load_shed` / `restore_zesa_grid`) and `scripts/systems/shadow_heat_director.gd`.
- **Headless Test Command:**
  ```bash
  godot --headless --path . --script res://tests/test_loc05_industrial_west.gd
  ```
