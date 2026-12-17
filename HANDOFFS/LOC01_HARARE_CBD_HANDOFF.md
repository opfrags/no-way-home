# LOC-01 — Harare CBD PBR District Handoff (`agent/gemini/LOC-01`)

**Claimed On `main`:** Commit `e18a2b5` (`MISSION_TASKBOARD.md` + `TASK_LOCKS.json`)  
**Branch:** `agent/gemini/LOC-01`  
**Coordinator:** `gemini-loc01-coordinator` (10 specialized sub-agents, `LOC01-A01`–`LOC01-A10`)  
**Missions Supported:** `M01, M05, M11, M19, M22, M25, M28, M30, M32, E01, E03, S06_01–04`

## Delivered Modules (All 10 Sub-Agents)
1. **A01 — Reference & Media Gate:** `assets/references/LOC-01/loc01_media_manifest.json` (real verified Harare CBD photo/video/lighting references).
2. **A02 — ZoneRoot_CBD & Filler Stripper:** `scenes/world/zones/cbd_loc01/zone_root_cbd.tscn`, `scripts/world/cbd_loc01/cbd_zone_controller.gd`, `scripts/world/cbd_loc01/cbd_filler_stripper.gd`.
3. **A03 — Joina City Hero Landmark & Interiors:** `scenes/world/zones/cbd_loc01/joina_city_hero.tscn`, `scripts/world/cbd_loc01/joina_city_interiors.gd` (sky-ramps, 2nd-floor glass booth for M01, service lifts, rooftop, ZESA emergency lights).
4. **A04 — Samora Machel Ave & Inez Terrace:** `scenes/world/zones/cbd_loc01/samora_machel_inez_corridor.tscn`, `data/zones/loc01_cbd_samora_inez.json`.
5. **A05 — First Street Mall & Africa Unity Square:** `scenes/world/zones/cbd_loc01/first_street_africa_unity.tscn`, `data/zones/loc01_cbd_first_st_unity.json`.
6. **A06 — Gulf Complex & Market Square:** `scenes/world/zones/cbd_loc01/gulf_complex_market_square.tscn`, `data/zones/loc01_cbd_gulf_market.json`.
7. **A07 — Copacabana & Fourth Street Kombi Ranks:** `scenes/world/zones/cbd_loc01/kombi_ranks_cbd.tscn`, `scripts/world/cbd_loc01/kombi_rank_dispatch.gd`.
8. **A08 — ZESA 12s Blackout & Genset Switchover:** `scripts/world/cbd_loc01/zesa_cbd_grid_controller.gd`, `scripts/world/cbd_loc01/zesa_genset_unit.gd`, `scenes/world/zones/cbd_loc01/zesa_cbd_gensets.tscn`.
9. **A09 — Bench Vision & 15-Mission Socket Registry:** `scripts/world/cbd_loc01/cbd_bench_vision_overlay.gd`, `scripts/world/cbd_loc01/cbd_mission_socket_registry.gd`, `data/zones/loc01_cbd_mission_sockets.json`.
10. **A10 — CBD Ambience & Crowd Locomotion:** `scripts/world/cbd_loc01/cbd_ambience_audio_rig.gd`, `scripts/world/cbd_loc01/cbd_crowd_behavior_profiles.gd`, `scenes/world/zones/cbd_loc01/cbd_ambience_crowd_rig.tscn`, `data/zones/loc01_cbd_ambience_locomotion.json`.

## Next Gate Before Merging to `main`
- Run Blender PBR `.glb` exports and capture Godot 4.3 Daytime + ZESA Blackout visual preview screenshots for owner approval before merging `agent/gemini/LOC-01` → `main` and marking `LOC-01` as `DONE`.
