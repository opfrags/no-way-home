# LOC-06 — West High-Density District Handoff (`ZoneRoot_WestHighDensity`)

**Branch:** `agent/gemini/LOC-06`  
**District:** West High-Density — KwaMereki (Warren Park D) & Highfield (Machipisa)  
**Engine Target:** Godot 4.3 Forward+ (strict-typed GDScript, zero warnings, zero primitive mesh placeholders)  
**Missions Supported:** `M07`, `M21`, `M29`, `E05`, `S01_01`, `S02_01`, `S02_04`  
**Vehicle Bay Hook:** `VEH-07` (Mdhara Chibwe's 1978 Peugeot 504 carport bay)

## Staged File Inventory
- `scenes/world/zones/west_high_density_loc06/zone_root_west_high_density.tscn` — Master district root (`ZoneRoot_WestHighDensity`) mounting both precincts, `CrowdBlendNavMesh`, `DistrictStreamingAnchor`, and `KwaMerekiAmbienceController`.
- `scenes/world/zones/west_high_density_loc06/kwamereki_braai_yard.tscn` — KwaMereki open-air gochi-gochi butcheries, braai drum ember lights, rising wood-smoke `GPUParticles3D`, ZESA floodlights + solar backup counter tube, PBR GLB mount sockets, static colliders, and mission sockets (`M07`, `M29`, `S02_01`, `S02_04`).
- `scenes/world/zones/west_high_density_loc06/highfield_chibwe_yard.tscn` — Highfield (Machipisa) council home row, Mdhara Chibwe's fenced yard, dedicated `Peugeot504Bay` (`Marker3D` + optional GLB mount socket for `VEH-07`), ZESA street/porch/carport lights + 12V car-battery backup lamp, static colliders, and mission sockets (`M21`, `E05`, `S01_01`).
- `scripts/world/west_high_density_loc06/west_high_density_zone_controller.gd` — `WestHighDensityZoneController`: strict-typed district controller handling manifest & mission socket JSON loading, legacy filler stripping, resilient optional GLB mounting (`ResourceLoader` + `GLTFDocument` fallback), `zesa_grid_listener` blackout switching, and `Peugeot504Bay` lookup.
- `scripts/world/west_high_density_loc06/kwamereki_ambience_controller.gd` — `KwamerekiAmbienceController`: strict-typed ambience & FX rig driving multi-harmonic charcoal ember flicker (persists through ZESA load-shedding), braai smoke intensity scaling by time-of-day, and acoustic noise-floor calculation for `M07` wiretap audio cover.
- `data/zones/loc06_west_high_density_manifest.json` — District manifest defining geo-anchors, precinct offsets, optional Blender PBR GLB paths, acoustic zones, `VEH-07` Peugeot 504 bay clearance, and ZESA feeder behavior.
- `data/zones/loc06_west_high_density_mission_sockets.json` — Complete mission socket registry for `M07`, `M21`, `M29`, `E05`, `S01_01`, `S02_01`, and `S02_04`.
- `HANDOFFS/LOC06_WEST_HIGH_DENSITY_HANDOFF.md` — This handoff document.

## Mission Socket Map

| Mission | Title | Precinct | Socket Node | Zone Position (m) |
| :--- | :--- | :--- | :--- | :--- |
| `M07` | Gochi-Gochi Wiretap | `kwamereki_braai_yard` | `Socket_M07_WiretapTable` | `[-34.5, 0.2, -9.2]` |
| `M21` | The Chikwanda Tape | `highfield_chibwe_yard` | `Socket_M21_ChikwandaTapeVault` | `[35.2, 0.2, 22.4]` |
| `M29` | Public Burn — West Corridor Relay | `kwamereki_braai_yard` | `Socket_M29_WestDropoff` | `[-14.0, 0.2, -2.0]` |
| `E05` | Ending 5 — Community Shield | `highfield_chibwe_yard` | `Socket_E05_ChibweCommunityRally` | `[19.5, 0.2, 19.5]` |
| `S01_01` | Echoes of the Bush — Part 1 | `highfield_chibwe_yard` | `Socket_S01_01_ChibwePorchBriefing` | `[29.2, 0.2, 23.0]` |
| `S02_01` | KwaMereki Nights — Part 1 | `kwamereki_braai_yard` | `Socket_S02_01_MerekiOpeningShift` | `[-25.5, 0.2, -19.2]` |
| `S02_04` | KwaMereki Nights — Part 4 | `kwamereki_braai_yard` | `Socket_S02_04_MerekiFinale` | `[-39.0, 0.2, -3.5]` |

## Integration & Verification Notes
- **PBR GLB Mounting:** `WestHighDensityZoneController.mount_all_optional_glbs()` automatically discovers every `Node3D` with `metadata/glb_path` under `PrecinctSockets` and mounts imported `PackedScene` `.glb` assets (with `GLTFDocument` runtime fallback when running headless/unimported). No low-poly primitive placeholder `MeshInstance3D` nodes are used.
- **ZESA Grid Hook (`SYS-02`):** `ZoneRoot_WestHighDensity` belongs to `zesa_grid_listener` and implements `on_zesa_grid_state_changed(powered: bool)`. When ZESA power drops, `loc06_zesa_lights` turn off, `loc06_backup_lights` (butchery solar tube & Chibwe's 12V car-battery work-lamp) turn on, and KwaMereki charcoal braai drum ember lights boost slightly while remaining continuously active.
- **Strict-Typed GDScript (Godot 4.3):** All variables, loop iterators, parameters, and return types are explicitly typed; `JSON.new()` is used with explicit `Variant` guards so Godot 4.3 emits zero `UNSAFE_PROPERTY_ACCESS`, `INFERRED_DECLARATION`, or `UNUSED_VARIABLE` warnings.
