# LOC-05 — Industrial West (Southerton / Workington) District Handoff (`agent/gemini/LOC-05`)

**Zone ID:** `LOC-05` (`ZoneRoot_IndustrialWest`)  
**District ID:** `industrial_west_workington`  
**Engine Target:** Godot 4.3 Forward+ (strict-typed GDScript, zero warnings)  
**World Anchor:** Southerton / Workington along Lytton Road (`lat -17.8660, lon 31.0220`; bbox `[-17.8900, -17.8420, 30.9980, 31.0460]`)  
**Missions Supported:** `M09`, `M12`, `M13`, `M24`, `S05_02`

## Staged Repo Deliverables

1. **Master Zone Root Scene:** `scenes/world/zones/industrial_west_loc05/zone_root_industrial_west.tscn`
   - Hosts `ZoneRoot_IndustrialWest` (`IndustrialWestZoneController`), `IndustrialWestNavMesh`, `LyttonRdCorridorCollider`, `LyttonRdStreetlights` (ZESA-reactive sodium corridor), `PrecinctSockets`, and `HeroGlbMounts` (safe runtime mounting for `southerton_grain_silos.glb`, `workington_foundry_hall.glb`, and optional LOC-05 PBR `.glb` packs via `ResourceLoader.exists()`).
2. **Workington ZESA Substation Scene:** `scenes/world/zones/industrial_west_loc05/workington_zesa_substation.tscn`
   - 132kV/33kV outdoor transformer yard, switchgear relay hall with 4 isolatable breakers (`feeder_132kv_north`, `feeder_33kv_lytton`, `feeder_33kv_southerton`, `turbine_bus_tie`), brick-and-steel turbine hall, 1250 kVA auxiliary diesel genset pad, perimeter palisade fence colliders, emergency red bulkhead lighting, and mission socket `Socket_M13_SubstationSwitchgear`.
3. **Lytton Rd & NRZ Rail Yards Scene:** `scenes/world/zones/industrial_west_loc05/lytton_rd_rail_yards.tscn`
   - Dual 1067 mm Cape-gauge NRZ rail sidings with buffer stops and dimmable rail signals, Workington logistics warehouse, Southerton scrap/lathe bay, bonded ex-Jap container yard, 10,000L Diesel Bowser staging pad, ZESA-linked yard floodlights, and 4 mission sockets (`M09`, `M12`, `M24`, `S05_02`).
4. **Master Zone Controller:** `scripts/world/industrial_west_loc05/industrial_west_zone_controller.gd`
   - Strict-typed `IndustrialWestZoneController` managing precinct lookup, legacy filler stripping, manifest/socket JSON loading, optional hero `.glb` mounting, and district-wide lighting propagation on ZESA state changes.
5. **Substation Controller & ZESA Grid Bridge:** `scripts/world/industrial_west_loc05/workington_substation_controller.gd`
   - Strict-typed `WorkingtonSubstationController` registered in group `zesa_grid_controllers` (with automatic discovery fallback on `zesa_grid_controller` for `scripts/systems/zesa_grid_controller.gd`).
   - Supports `trigger_feeder_trip()`, `sabotage_switchgear_feeder()`, `sabotage_auxiliary_diesel()`, and `set_breaker_closed()`, honoring the 12.0 s ATS switchover blind spot and 90.0 s contaminated diesel extended blackout, with standalone timer fallback when run in isolation.
6. **District Manifest:** `data/zones/loc05_industrial_west_manifest.json`
   - Canonical metadata, Harare coordinate bounds, corridors, precinct definitions, hero `.glb` paths, ZESA schedule windows (`[5.0, 8.0]`, `[17.0, 21.0]`), and group contracts.
7. **Mission Socket Registry:** `data/zones/loc05_industrial_west_mission_sockets.json`
   - Maps all 5 LOC-05 mission sockets (`M09`, `M12`, `M13`, `M24`, `S05_02`) with exact world and precinct-local coordinates matching the `Marker3D` nodes in the `.tscn` scenes.

## Mission Socket Index

| Mission | Title | Precinct | Marker Node | World Position (m) |
| :--- | :--- | :--- | :--- | :--- |
| `M09` | Ex-Jap Express | `lytton_rd_rail_yards` | `Socket_M09_ExJapBondedYard` | `[24.0, 0.2, 24.0]` |
| `M12` | Diesel and Dust | `lytton_rd_rail_yards` | `Socket_M12_BowserFuelSiding` | `[54.0, 0.2, 2.0]` |
| `M13` | The Blackout Protocol | `workington_zesa_substation` | `Socket_M13_SubstationSwitchgear` | `[-42.0, 0.2, -12.0]` |
| `M24` | Act IV — Rail Siding Interdiction | `lytton_rd_rail_yards` | `Socket_M24_RailSidingMarshalling` | `[36.0, 0.2, 16.0]` |
| `S05_02` | Bheki's Iron — Part 2 | `lytton_rd_rail_yards` | `Socket_S05_02_WorkingtonScrapBay` | `[18.0, 0.2, 4.0]` |

## Integration Notes

- **ZESA Grid Bridging:** `WorkingtonSubstationController` joins `zesa_grid_controllers`, `zesa_grid_listener`, and `zesa_power_consumer` on `_ready()`, discovers any global `ZesaGridController` in `zesa_grid_controllers` or `zesa_grid_controller`, and registers `industrial_west_workington` automatically.
- **Asset Safety:** No missing external resource references exist in any `.tscn`; optional Blender PBR `.glb` models in `assets/blender/southerton_workington/` and `assets/blender/industrial_west_loc05/` are loaded dynamically via `ResourceLoader.exists()`.
