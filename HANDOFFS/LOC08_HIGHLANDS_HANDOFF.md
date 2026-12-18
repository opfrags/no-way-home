# LOC-08 — Highlands (`ZoneRoot_Highlands`) District Handoff

**Zone ID:** `LOC-08` (`highlands_loc08`)  
**Engine Target:** Godot 4.3 Forward+ (`forward_plus`), strict-typed GDScript, zero warnings  
**Missions Supported:** `M06`, `M12`, `M13`, `M21`, `S07_01` (`NITE-01`)  
**Anchor Coordinates:** Highlands, Harare (`-17.7990, 31.0900` — ED Mnangagwa Rd / Arcturus Rd & 1 Hurworth Rd)

## 1. Staged Deliverables
| Repo Path | Role |
|---|---|
| `scenes/world/zones/highlands_loc08/zone_root_highlands.tscn` | Master `ZoneRoot_Highlands` scene mounting both Highlands precincts, `NavigationRegion3D`, and optional Enterprise Gate GLB mount |
| `scenes/world/zones/highlands_loc08/highlands_solar_mansion.tscn` | Highlands Fortified Solar Mansion compound: 3m electric durawall, motorized gate, 60kVA Generator House, Subterranean Vault (`-4.5 m`), and `M06`/`M12`/`M13`/`M21` sockets |
| `scenes/world/zones/highlands_loc08/queen_of_hearts_market.tscn` | Highlands Park & Queen of Hearts Market (`1 Hurworth Rd`): fairy-lit lounge & craft bar, artisan stalls, Design Quarters studio wing, 18m elevated pedestrian footbridge, and `S07_01` sockets |
| `scripts/world/highlands_loc08/highlands_zone_controller.gd` | `HighlandsZoneController` (`Node3D`): ZESA grid listener, JSON manifest/socket loader, mansion blackout bridge, and resilient optional GLB mounter |
| `scripts/world/highlands_loc08/solar_mansion_power_controller.gd` | `SolarMansionPowerController` (`Node3D`): 6-state power/security machine with 12s genset switchover blind spot and 90s sabotaged power-cut timer |
| `data/zones/loc08_highlands_manifest.json` | Canonical LOC-08 district manifest, precinct offsets, feature metadata, ZESA light groups, and optional PBR GLB paths |
| `data/zones/loc08_highlands_mission_sockets.json` | Canonical mission socket registry for `M06`, `M12`, `M13`, `M21`, and `S07_01` (primary + secondary sockets) |
| `HANDOFFS/LOC08_HIGHLANDS_HANDOFF.md` | District architecture, state machine specification, and integration guide |

## 2. Highlands Fortified Solar Mansion — 90s Power-Cut State Machine
Implemented in `SolarMansionPowerController` (`scripts/world/highlands_loc08/solar_mansion_power_controller.gd`):
- **`GRID_NORMAL`**: ZESA grid online; 3m electric durawall energized (`monitoring = true`), Subterranean Vault maglock engaged, perimeter floodlights active.
- **`SOLAR_INVERTER_ONLINE`**: ZESA outage covered by rooftop solar PV + battery bank; perimeter security remains live until inverter is tripped.
- **`GENSET_SWITCHOVER_BLIND_SPOT` (`12.0 s`)**: Brief ATS cutover window to the 60kVA Generator House; electronic security blind and durawall de-energized; transitions to `GENSET_60KVA_ONLINE` if diesel is clean or directly into `SABOTAGED_POWER_CUT_90S` if diesel was contaminated (`M12`).
- **`GENSET_60KVA_ONLINE`**: 60kVA diesel generator powering compound; sabotaging fuel feed immediately triggers `SABOTAGED_POWER_CUT_90S`.
- **`SABOTAGED_POWER_CUT_90S` (`90.0 s`)**: Triggered by `trigger_sabotaged_power_cut()` (`M13` ATS breaker / `M12` contaminated diesel). De-energizes the 3m electric durawall (`DurawallElectricHazard`), unlocks the Subterranean Vault maglock (`VaultMaglockDoor` collision disabled), kills security floodlights, activates red/amber low-voltage emergency lights, and emits `power_cut_tick(remaining_s, total_s)` each second until `power_cut_expired` -> `RECOVERY_REBOOT` (`6.0 s`).

## 3. Highlands Park & Queen of Hearts Market (`1 Hurworth Rd`)
- **Fairy-Lit Lounge**: Timber deck, craft bar pavilion, artisan stalls, and inverter-backed warm `highlands_fairy_lights` (dim slightly from `1.65` to `1.15` during ZESA blackouts rather than going dark).
- **Design Quarters**: West boutique studio wing with warm gallery lighting and courtyard vantage socket (`Socket_S07_01_DesignQuartersVantage`).
- **Pedestrian Footbridge**: Walkable `18.0 m × 3.2 m` elevated span at `Y = 3.6 m` with west/east ramps, guardrails, and `PARelayTapArea` (`Socket_S07_01_FootbridgePARelay`) for Tendai's PA relay tap.

## 4. Mission Sockets (`loc08_highlands_mission_sockets.json`)
- **`M06` (The Architect's Test)**: `Socket_M06_ArchitectsTestGate` at zone `[-42.0, 0.2, -0.5]`
- **`M12` (Diesel and Dust)**: `Socket_M12_GeneratorFuelValve` at zone `[-20.0, 0.5, -11.5]`
- **`M13` (The Blackout Protocol)**: `Socket_M13_BlackoutProtocolBreaker` at zone `[-21.5, 1.1, -14.5]`
- **`M21` (The Chikwanda Tape)**: `Socket_M21_ChikwandaVaultConsole` at zone `[-42.0, -4.2, -36.5]`
- **`S07_01` (Queen of Hearts — Highlands Park / NITE-01)**: `Socket_S07_01_QueenOfHeartsLounge` at zone `[30.0, 0.2, 18.0]`, plus `Socket_S07_01_FootbridgePARelay` (`[44.0, 3.8, 40.0]`) and `Socket_S07_01_DesignQuartersVantage` (`[18.0, 0.2, 20.0]`)
