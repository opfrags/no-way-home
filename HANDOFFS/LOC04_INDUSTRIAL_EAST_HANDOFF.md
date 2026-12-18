# LOC-04 Handoff — Industrial East District (`ZoneRoot_IndustrialEast`)

- **Task ID**: `LOC-04`
- **District**: Industrial East — Graniteside Industrial Yards, Bheki's Foundry & Lathe Shop, and Msasa Fuel Depot
- **Engine Contract**: Godot 4.3 Forward+, strict-typed GDScript, zero warnings, `NodePath` exports + `get_node_or_null()`, HarareGeo (`1 unit = 1 m`, `+X` East, `-Z` North, `+Y` Up, origin `(-17.8292, 31.0522)` at Samora Machel Ave × Julius Nyerere Way).
- **Setting Lock**: 100% Harare, Zimbabwe (Graniteside Kelvin Rd South / Seke Rd & Msasa Mutare Rd / Martin Dr); zero gun shops; 4-Tier Shadow Heat; `SYS-02` `ZesaGridController` compatible (`12.0 s` ATS switchover blind spot & `90.0 s` contaminated diesel blackout window).
- **Supported Missions**: `M03`, `M04`, `M10`, `M12`, `M24`, `M29`, `S05_01`, `S05_02`, `S05_03`, `S05_04`.

## 1. Staged File Map (9 Files)

### Scenes (`scenes/world/zones/industrial_east_loc04/`)
- `scenes/world/zones/industrial_east_loc04/zone_root_industrial_east.tscn` — Master district root (`ZoneRoot_IndustrialEast`) with `PrecinctSockets` (`Socket_GranitesideYards`, `Socket_BhekisFoundry`, `Socket_MsasaFuelDepot`), inline Graniteside industrial yard apron/warehouses/lighting, `ZesaIndustrialRoot` (33kV substation & backup genset marker), `AmbienceAudioRoot`, and 10 `MissionSockets` markers.
- `scenes/world/zones/industrial_east_loc04/bhekis_foundry_interior.tscn` — Hero interior (`BhekisFoundryInterior`) with Layer-1 world colliders, center lathe, molten induction furnace crucible, MIG welding bench, Bheki's foreman desk, movable overhead crane hoist, roller shutter door, 7 interactive `Area3D` sockets (Layer-2 player mask), high-bay + inverter emergency + furnace glow + pulsed welding arc lights, and yard/rear-alley spawn markers.
- `scenes/world/zones/industrial_east_loc04/msasa_fuel_depot.tscn` — Msasa Fuel Depot compound (`MsasaFuelDepot`) featuring 4 cylindrical bulk storage tanks (`Tank_01_Diesel_North`, `Tank_02_Petrol_North`, `Tank_03_Diesel_South`, `Tank_04_JetA1_Reserve`) inside concrete secondary containment bund walls, `Bay2LoadingGantry` (canopy, raised `4.2 m` operator deck, tanker lane, pump control socket), 4 interactive fuel valve state triggers (`Valve_MainIntake_V1`, `Valve_Tank01Feed_V2`, `Valve_Bay2Gantry_V3`, `Valve_BundDrain_V4`), perimeter security boom gate, and ZESA-aware yard/gantry/hazard lighting.

### Controllers (`scripts/world/industrial_east_loc04/`)
- `scripts/world/industrial_east_loc04/industrial_east_zone_controller.gd` (`IndustrialEastZoneController`) — Streams precincts via `ResourceLoader.load_threaded_request` across `220 m / 520 m / 1050 m` LOD tiers (`120 m` hysteresis), exposes `mount_precinct_immediate()`, propagates `SYS-02` ZESA blackout & `12.0 s` / `90.0 s` electronic security blind-spot states, tracks 4-Tier Shadow Heat, and resolves mission sockets from JSON/markers.
- `scripts/world/industrial_east_loc04/bhekis_foundry_controller.gd` (`BhekisFoundryController`) — Drives all 7 interior sockets (`center_lathe`, `induction_furnace`, `welding_bench`, `bheki_desk`, `roller_shutter`, `rear_alley_exit`, `overhead_crane`), lathe fabrication jobs (`S05_01`–`S05_04`, `M10`), furnace thermal glow inertia, pulsed welding arc lighting, and ZESA blackout fallback.
- `scripts/world/industrial_east_loc04/msasa_depot_controller.gd` (`MsasaDepotController`) — Implements typed `ValveState` state machine (`CLOSED`, `OPEN`, `PRESSURIZED`, `VENTING_SABOTAGED`, `LOCKED_OUT`) across `V1`–`V4`, recomputes Bay 2 gantry transfer flow (`1450 L/min`) and Tank 01 manifold pressure (`bar`), triggers `vapor_pressure_vent` / `bund_fuel_spill` hazards, and wires Tank 01 diesel sabotage directly into the `90.0 s` ZESA extended blackout window.

### Data & Documentation
- `data/zones/loc04_industrial_east_manifest.json` — District AABB, HarareGeo coordinates, LOD/ZESA config, precinct definitions, valve/tank inventories, and optional GLB cross-reference (`res://assets/blender/greendale_msasa/msasa_gantry_crane.glb`).
- `data/zones/loc04_industrial_east_mission_sockets.json` — World-space mission sockets, facing yaws, Shadow Heat tiers, and Bench Vision tags for `M03`, `M04`, `M10`, `M12`, `M24`, `M29`, and `S05_01`–`S05_04`.
- `HANDOFFS/LOC04_INDUSTRIAL_EAST_HANDOFF.md` — This handoff summary.

## 2. Integration & Verification Checklist

1. **Zero Broken References**: All `.tscn` files reference only staged LOC-04 scripts and embedded `SubResource` meshes/materials/shapes so scenes open cleanly in Godot 4.3 Forward+ without missing `.glb` errors.
2. **SYS-02 ZESA Compatibility**: `ZoneRoot_IndustrialEast` joins groups `loc04_zone_root`, `zesa_listener`, and `zesa_power_consumer` and implements `set_zesa_blackout()`, `on_zesa_blackout()`, `on_zesa_grid_state_changed()`, and `set_district_power()`.
3. **Recommended Smoke Command** (once promoted into repo root):
   ```bash
   godot --headless --path . --check-only --script res://scripts/world/industrial_east_loc04/industrial_east_zone_controller.gd
   godot --headless --path . --check-only --script res://scripts/world/industrial_east_loc04/bhekis_foundry_controller.gd
   godot --headless --path . --check-only --script res://scripts/world/industrial_east_loc04/msasa_depot_controller.gd
   ```
