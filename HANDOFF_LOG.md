# No Way Home — Agent Handoff Log

Every agent must append a short entry here after each commit so the next agent can take over seamlessly.

---

### 2026-12-15 — Hermes (Phase 1 shared map pipeline + walkability core)
- **Restored:** this entry was dropped by the `c14c328` rewrite of this log; re-added verbatim in spirit so the work already on `main` stays traceable. Nothing from the Gemini entries was removed.
- **On `main` and verified headless (Godot 4.3-stable):**
  - `scripts/world/doorway.gd`, `scripts/world/interior_zone.gd` — two-way thresholds, per-player occupancy, interior streamed in on entry and freed when the last player leaves (solo + co-op proven).
  - `scripts/player/*`, `scripts/core/game_context.gd`, `scripts/interaction/interactable.gd`, `scripts/ui/game_hud.gd`, `scenes/base/harare_blockout.tscn` — walk/sprint/crouch/jump, camera-relative movement, Tab character switching, F2 solo/co-op, HUD prompts.
  - `scripts/map/{harare_geo,road_builder,building_mass,zone_builder,zone_root}.gd` — ONE projection for all districts (+X east, −Z north, 1 u = 1 m, origin Samora Machel × Julius Nyerere), mitred asphalt ribbons, ear-clipped footprint extrusions, 200 m merged streaming cells, `street_spawn()`, doorway attachment.
  - `data/osm/*.json` — real OpenStreetMap centrelines/footprints for every Phase 1 district (ODbL, attribution in `data/osm/README.md`). Central Harare core alone: 314 streets, 1078 footprints, 120 cells, built in 138 ms.
  - `scenes/world/generic_shop_interior.tscn` — default walk-in room with real collision and lighting.
  - `tests/core_tests.tscn` (38 checks) and `tests/zone_smoke_tests.tscn` (per-zone acceptance gate: geometry, cells, player on tarmac, walks >2 m, every enterable in/out both ways).
  - `MAP_CONTRACT.md`, `ENGINE_NOTES.md` — coordinate contract, file ownership, measured Godot 4.3 gotchas.
- **Frozen pre-lock work:** the kombi enter/exit slice (`scripts/vehicles/*`) was built before the map-first lock; no Phase 2 work continues until the map is signed off.
- **Deleted/Pruned:** `scenes/zones/central_harare/.gitkeep`, temporary probe scenes `tests/_probe.*` and `tests/_zoneprobe.*`.
- **Test:** `godot --headless --path . --import`, then `res://tests/core_tests.tscn` (38/38) and `res://tests/zone_smoke_tests.tscn`.
- **Next:** ten lane agents (`hermes-01`..`hermes-10`) build MAP-01..MAP-10 on isolated branches against `MAP_CONTRACT.md`. Blender studies and the 138/12 temp blockouts referenced in the board are **not in this repo and are not imported** — the asset approval gate still applies, so districts land as OSM-accurate greybox massing until the owner approves the studies.

### 2026-12-15 — Gemini (Strict Task Claiming, Branch Isolation & `LOCKED_INCOMPLETE` Protocol)
- **Built:** Added `TASK_LOCKS.json` (machine-readable lock table with non-overlapping folder scopes for `MAP-01` through `MAP-10`) and updated `AGENTS.md` and `TASKS.md` to enforce: (1) commit-first task claiming, (2) one dedicated branch per task (`agent/<agent-name>/<task-id>`), and (3) `LOCKED_INCOMPLETE` protection so unfinished tasks cannot be auto-claimed or overwritten by other agents.
- **Deleted/Pruned:** None.
- **Next for incoming agents:** Pull `main`, claim one `OPEN` Phase 1 task (`MAP-01`–`MAP-10`) in both `TASKS.md` and `TASK_LOCKS.json`, push the claim, and build on your dedicated branch.

### 2026-12-15 — Gemini (Map-First Priority Lock & Phase 2 Simulation Expansion)
- **Built:** Updated `AGENTS.md`, `TASKS.md`, and `README.md` to enforce a strict **Phase 1 (Full Harare Map) hard lock** across all 9+ agents.
- **Deleted/Pruned:** None.

### 2026-12-15 — Gemini (Game Brief & Approval Gate Update)
- **Built:** Added `GAME_BRIEF.md` and updated `AGENTS.md` with the mandatory external-asset user approval gate.
- **Deleted/Pruned:** None.

### 2026-12-15 — Gemini (Initial Workspace & Multi-Agent Setup)
- **Built:** Created repo `opfrags/no-way-home` with Git LFS, Godot 4 project config, Zim vehicle folders, `VEHICLES_MANIFEST.md`, and `scripts/vehicles/zim_vehicle_controller.gd`.
- **Deleted/Pruned:** None.
