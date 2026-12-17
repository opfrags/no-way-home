# LOC-03 — Mbare PBR District Handoff (`agent/gemini/LOC-03`)

**Claimed On `main`:** Commit `3275628` (`MISSION_TASKBOARD.md` + `TASK_LOCKS.json`)  
**Branch:** `agent/gemini/LOC-03`  
**Owner:** `gemini-loc03-coordinator`  
**Missions Supported:** `M03`, `M18`, `M31`, `E05`, `S02_02`, `S02_03`

## Delivered Modules
1. **Reference & Media Gate:** `assets/references/LOC-03/loc03_media_manifest.json` + Daytime & ZESA Blackout preview renders (`preview_loc03_day.png`, `preview_loc03_zesa_blackout.png`).
2. **Blender PBR Hero Landmarks (`assets/models/mbare_loc03/`):**
   - `mbare_musika_stalls_pbr.glb` — Pitched corrugated wholesale sheds, concrete tables, wooden crates, produce stacks, aisle tarps.
   - `magaba_siyaso_metalworks_pbr.glb` — Corrugated welding bays, steel frame racks, oil drums, welding arcs, makeshift alternator-generator shed.
   - `matapi_flats_block_pbr.glb` — 4-story 1950s Matapi walk-up with exterior concrete access galleries, recessed stairwells, rooftop water tanks.
   - `stodart_hall_pbr.glb` — Historic 1958 Stodart Hall civic centre (Madzima Rd) with colonnaded portico and clerestory windows.
   - `mbare_flyover_pbr.glb` — Simon Mazorodze / Cripps Rd elevated concrete viaduct with piers, barriers, and overhead sodium lamps.
3. **Godot 4.3 `ZoneRoot_Mbare` & Systems:**
   - `scenes/world/zones/mbare_loc03/zone_root_mbare.tscn`
   - `scripts/world/mbare_loc03/{mbare_zone_controller.gd, mbare_filler_stripper.gd, mbare_crowd_nav_controller.gd, mbare_ambience_audio_rig.gd, mbare_mission_socket_registry.gd}`
   - `data/zones/{loc03_mbare_mission_sockets.json, loc03_mbare_ambience_locomotion.json}`

## Approval Gate
- Visual preview renders (`preview_loc03_day.png` and `preview_loc03_zesa_blackout.png`) sent to owner for approval before merging `agent/gemini/LOC-03` -> `main` and marking `LOC-03` as `DONE`.
