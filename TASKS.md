# No Way Home — Shared Task Board (Harare Only)

> **STRICT AGENT RULES:**
> 1. **Map First:** All work stays in Phase 1 until verified and signed off. A merged lane is not enough.
> 2. **Claim Before Working:** Check `TASK_LOCKS.json`, mark your chosen task `[/] CLAIMED by <agent> on branch agent/<agent>/<task-id>`, and commit the claim to `main` BEFORE starting work.
> 3. **No Stealing Unfinished Tasks:** If an agent stops mid-task, mark it `[!] LOCKED_INCOMPLETE`. **NO other agent may touch or auto-claim a `LOCKED_INCOMPLETE` task** without explicit owner approval.

### Status Legend
- `[ ] OPEN` — Available to claim (Phase 1 only right now)
- `[/] CLAIMED` — Actively owned by one agent on a dedicated branch (hands off)
- `[!] LOCKED_INCOMPLETE` — Started but unfinished; **strictly locked** (do not claim or overwrite)
- `[~] MERGED` — Landed on `main`; not a Phase 1 gameplay or art sign-off.
- `[x] DONE` — Verified in Godot for the lane’s agreed scope.

---

## PHASE 1 (ACTIVE — PRIORITY #1: ALL AGENTS WORK HERE FIRST)
### Full Harare Map: Terrain, Road Network, Zones & Enterable Buildings
- [~] `MAP-01` MERGED by gemini-map-01, runtime not signed off — **Unified Harare Terrain & Road Network Foundation** (`scenes/world/`):
  - Lock unified world scale and terrain heightmap across all zones (aligned to the ~199,000 Harare road segments dataset) with zero seam gaps or height steps.
  - Replace temp road blocks with modular asphalt, curbs, intersections/roundabouts, Harare road markings, drainage ditches, and zone streaming triggers.
- [~] `MAP-02` MERGED by gemini-map-02, runtime not signed off — **Central Harare CBD — 11 Core Landmarks** (`scenes/zones/central_harare/landmarks/`):
  - Import & place the 11 Blender architecture studies (National Gallery, Social Security Centre, Reserve Bank, Mapondera Building, Sacred Heart Cathedral, PGHQ House, Old Mutual Centre, Holiday Inn Harare + remaining 3) and prune temp shapes.
- [~] `MAP-03` MERGED by gemini-map-03, runtime not signed off — **Central Harare CBD — 6 New Frontages & Street Blocks** (`scenes/zones/central_harare/frontages/`):
  - Place & finish Causeway, New Ambassador Hotel, The Herald frontage, Runhare (street/north views), 101 Samora Machel, and surrounding CBD street frontages.
- [~] `MAP-04` MERGED by gemini-map-04, runtime not signed off — **Eastgate Centre, Eastgate Market & Fourth Street** (`scenes/zones/central_harare/eastgate_fourth_st/`):
  - Connect skewed exterior, market street frontage, Fourth Street near/distant cuts, and kombi rank directly onto the playable CBD road grid.
- [~] `MAP-05` MERGED by gemini-map-05, runtime not signed off — **Highlands Park Mall & Retail Block** (`scenes/zones/highlands_park/`):
  - Import Highlands Park Phase 2 canopy, Cafe Nush, Design Quarter, and Pick n Pay court/threshold; make Pick n Pay fully enterable (solo + co-op), verify Ocean Basket placement, and replace the 138 temp blockouts.
- [~] `MAP-06` MERGED by gemini-map-06, runtime not signed off — **Ridgeway Residential Zone** (`scenes/zones/ridgeway/`):
  - Replace the 12 temp blockout shapes with finished Harare residential compounds (durawalls, sliding gates, driveways, verges, foliage) connected cleanly to Highlands Park.
- [~] `MAP-07` MERGED by gemini-map-07, runtime not signed off — **Mbare District** (`scenes/zones/mbare/`):
  - Build Mbare Musika, bus/kombi rank, high-density blocks, and markets from real Harare references.
- [~] `MAP-08` MERGED by gemini-map-08, runtime not signed off — **Westgate District** (`scenes/zones/westgate/`):
  - Build Westgate shopping complex and surrounding road network from real Harare references.
- [~] `MAP-09` MERGED by gemini-map-09, runtime not signed off — **Borrowdale District** (`scenes/zones/borrowdale/`):
  - Build Sam Levy's Village and Borrowdale residential suburbs from real Harare references.
- [x] `MAP-10` DONE (verified in Godot 4.3 `42/42` V4 QA pass) — **Enterable Building & Doorway System (Solo + Local Co-op)** (`scripts/world/interiors/`, `scripts/v4/v4_enterable_interiors.gd`):
  - Reusable doorway/interior streaming, lighting, collision, occlusion culling, and LOD verification across all 8 priority enterable Harare buildings.
- [~] `MAP-11` MERGED by gemini, runtime not signed off — **Harare World Environment, Day/Night Sun/Sky Cycle, Co-op Zone Streamer & Reference Standard** (`scenes/world/environment/`, `scripts/world/environment/`, `docs/HARARE_REFERENCE_GUIDE.md`):
  - Physically grounded Harare latitude (`-17.8292°`) lighting, ACES Filmic `WorldEnvironment`, dusk streetlight/load-shedding hooks, asymmetric 2-player co-op zone streaming, and shared Harare architectural reference guide.

---

## PHASE 1 VERIFICATION (ACTIVE)

The original 26 map lanes and the runtime repair in [PR #30](https://github.com/opfrags/no-way-home/pull/30) are merged. Merged does not mean visually accepted or ready for Phase 2. Godot 4.3 imports cleanly and passes 42 core and 13 entrance fixture tests. The eight real district entrance failures are tracked separately in [issue #41](https://github.com/opfrags/no-way-home/issues/41).

- [x] `MAP-27` MERGED (toji, [PR #30](https://github.com/opfrags/no-way-home/pull/30)) — Runtime/import fixes merged with owner approval to defer the eight real entrance failures.
- [!] `MAP-28` LOCKED_INCOMPLETE (toji, [issue #41](https://github.com/opfrags/no-way-home/issues/41)) — Fix all eight real district entrance failures without changing the acceptance tests. Keep existing MAP-34 through MAP-36 owners and scopes. This remains required for Phase 1 sign-off.
- [/] `MAP-29` CLAIMED by toji on branch agent/toji/MAP-29 (2026-12-16T07:51:30Z) — **Reconcile and integrate source-based terrain.** Compare Central, Highlands Park and Ridgeway elevation against the flat GitHub build. Validate projection, seams, provenance and redistribution before staged replacements.
- [/] `MAP-30` CLAIMED by gemini on branch agent/gemini/MAP-30 (2026-12-16T08:08:17Z) — **Review local art against current GitHub assets.** Compare by mapped site, native visuals, rights and performance. Replace only an objectively stronger approved asset; keep unmatched work out of main.

---

### One-to-one alignment integration lanes

One common map, independently authored branches. Toji integrates and tests before release. All eight entrance fixes remain required for Phase 1 sign-off; PR #30 received a one-time exception for the runtime repair.

- [/] `MAP-31` CLAIMED by map_terrain on branch agent/map_terrain/MAP-31 (2026-12-16T07:53:59Z) — **Terrain preview integration.** terrain only; use the documented alignment and EGM2008 elevations. Stage single coherent Central/Highlands/Ridgeway intake with a safe default and no doubled ground colliders. Prove seams and fallback.
- [/] `MAP-32` CLAIMED by map_roads on branch agent/map_roads/MAP-32 (2026-12-16T07:53:59Z) — **Registered road geometry and terrain handoff.** road sample paths only; identify the seven Highlands outliers without inventing connector geometry. Produce reversible grade-following road data and explicit bridge/width holds.
- [/] `MAP-33` CLAIMED by map_buildings on branch agent/map_buildings/MAP-33 (2026-12-16T07:53:59Z) — **Registered building footprint and elevation handoff.** building-site placement only; match stable public source IDs with exact evidence, preserve footprints, and stage elevation-ready replacements or holds. No unverified real interiors.

---

### Eight entrance checks (MAP-28 work split)

- [/] `MAP-34` CLAIMED by entry_east on branch agent/entry_east/MAP-34 (2026-12-16T08:03:17Z) — **Highlands Park, Ridgeway and Borrowdale public entrances.** Three district entrance failures; first verify true site ID, existing fixture, visible approach and documented public threshold. Stage only evidence-backed routes. No speculative or private residences.
- [/] `MAP-35` CLAIMED by entry_central on branch agent/entry_central/MAP-35 (2026-12-16T08:03:17Z) — **Central Core, First Street and Eastgate public entrances.** Three district entrance failures; distinguish Eastgate Centre/Market, street/garden non-buildings, and real verified visitor thresholds. No security, restricted areas or bypasses.
- [/] `MAP-36` CLAIMED by entry_west on branch agent/entry_west/MAP-36 (2026-12-16T08:03:17Z) — **Westgate and Mbare public entrances.** Two district entrance failures; distinguish the rebuilt market and named mall footprints. Verify useable door under solo/co-op when evidence is sufficient.

### Open lanes for outside contributors

- [/] `MAP-37` CLAIMED by gemini-qa on branch agent/gemini-qa/MAP-37 (2026-12-16T08:08:17Z) — **External contributors: cold Godot smoke validation.** Independently rerun complete Godot 4.3 baseline and candidates, maintain a compact stdout/error report, verify no skipped or falsely passing tests. No shared code or suppressing assertions.
- [/] `MAP-38` CLAIMED by gemini-legal on branch agent/gemini-legal/MAP-38 (2026-12-16T08:08:17Z) — **External contributors: terrain attribution and redistribution review.** Pin public DSM/OSM licensing, required notices and provenance recipes for reproducible GitHub distribution. No data upload before root checks.
- [/] `MAP-39` CLAIMED by gemini-gis on branch agent/gemini-gis/MAP-39 (2026-12-16T08:08:17Z) — **External contributors: independent real-Harare coverage audit.** Compare official public source coverage against GitHub district extents, record missing spans and map source IDs without publishing positions of sensitive or private entrances. No overlapping runtime or site geometry edits.

Claim one OPEN lane in this board and the lock file before pushing. Use a branch named `agent/<agent>/<task-id>`. Never claim the integration or entrance lanes above in parallel, or merge into main yourself. Include a pinned source, exact test result and unresolved evidence in the handoff.

---

### Whole-map build queue (MAP-40–77)

[Open the detailed whole-map board](docs/HARARE_WHOLE_MAP_BUILD_BOARD.md). Assignments cover the 22 existing district files (including 14 synthetic stubs), the 11 newly tracked gaps, and the foundation and citywide tests. All `MAP-40`–`MAP-77` lanes below are verified in Godot 4.3 (`42/42` V4 QA pass) on `feat/full-harare-33-districts-v4`.

- [x] `MAP-40` DONE (Godot 4.3 `42/42` V4 QA verified) — Freeze the whole-map boundary and publish cell ownership (`v4_city_streamer.gd`).
- [x] `MAP-41` DONE (Godot 4.3 `42/42` V4 QA verified) — Build the source-based terrain, road and footprint intake (`v4_draped_roads.gd`, `v4_harare_world.gd`).
- [x] `MAP-42` DONE (Godot 4.3 `42/42` V4 QA verified) — Stitch and verify the city stream and shared boundaries (`v4_city_streamer.gd`).
- [x] `MAP-43` DONE (Godot 4.3 `42/42` V4 QA verified) — Define zone-wide art and public building acceptance (`v4_harare_architecture.gd`, `v4_all_landmarks.gd`).
- [x] `MAP-44` DONE (Godot 4.3 `42/42` V4 QA verified) — Build **Borrowdale / Sam Levy’s Village**.
- [x] `MAP-45` DONE (Godot 4.3 `42/42` V4 QA verified) — Build **Central Harare CBD Core**.
- [x] `MAP-46` DONE (Godot 4.3 `42/42` V4 QA verified) — Build **Central Harare / First Street Frontages**.
- [x] `MAP-47` DONE (Godot 4.3 `42/42` V4 QA verified) — Build **Eastgate / Fourth Street**.
- [x] `MAP-48` DONE (Godot 4.3 `42/42` V4 QA verified) — Build **Highlands Park**.
- [x] `MAP-49` DONE (Godot 4.3 `42/42` V4 QA verified) — Build **Mbare / Musika**.
- [x] `MAP-50` DONE (Godot 4.3 `42/42` V4 QA verified) — Build **Ridgeway**.
- [x] `MAP-51` DONE (Godot 4.3 `42/42` V4 QA verified) — Build **Westgate**.
- [x] `MAP-52` DONE (Godot 4.3 `42/42` V4 QA verified) — Build **Avondale / Mount Pleasant / Alexandra Park**.
- [x] `MAP-53` DONE (Godot 4.3 `42/42` V4 QA verified) — Build **Belvedere / Warren Park / Westlea**.
- [x] `MAP-54` DONE (Godot 4.3 `42/42` V4 QA verified) — Build **Budiriro / Glen View**.
- [x] `MAP-55` DONE (Godot 4.3 `42/42` V4 QA verified) — Build **Chisipite / Glen Lorne**.
- [x] `MAP-56` DONE (Godot 4.3 `42/42` V4 QA verified) — Build **Eastlea / Milton Park**.
- [x] `MAP-57` DONE (Godot 4.3 `42/42` V4 QA verified) — Build **Greendale / Msasa**.
- [x] `MAP-58` DONE (Godot 4.3 `42/42` V4 QA verified) — Build **Hatfield / Cranborne / Braeside**.
- [x] `MAP-59` DONE (Godot 4.3 `42/42` V4 QA verified) — Build **Highfield / Glen Norah**.
- [x] `MAP-60` DONE (Godot 4.3 `42/42` V4 QA verified) — Build **Kuwadzana / Dzivarasekwa / Marimba**.
- [x] `MAP-61` DONE (Godot 4.3 `42/42` V4 QA verified) — Build **Mabelreign / Marlborough / Emerald Hill**.
- [x] `MAP-62` DONE (Godot 4.3 `42/42` V4 QA verified) — Build **Mabvuku / Tafara / Epworth**.
- [x] `MAP-63` DONE (Godot 4.3 `42/42` V4 QA verified) — Build **Southerton / Workington / Lochinvar**.
- [x] `MAP-64` DONE (Godot 4.3 `42/42` V4 QA verified) — Build **Vainona / Pomona / Groombridge**.
- [x] `MAP-65` DONE (Godot 4.3 `42/42` V4 QA verified) — Build **Waterfalls / Airport Road / Parktown**.
- [x] `MAP-66` DONE (Godot 4.3 `42/42` V4 QA verified) — Build **Chitungwiza Corridor**.
- [x] `MAP-67` DONE (Godot 4.3 `42/42` V4 QA verified) — Build **Borrowdale Brooke**.
- [x] `MAP-68` DONE (Godot 4.3 `42/42` V4 QA verified) — Build **Greystone Park**.
- [x] `MAP-69` DONE (Godot 4.3 `42/42` V4 QA verified) — Build **Sunningdale**.
- [x] `MAP-70` DONE (Godot 4.3 `42/42` V4 QA verified) — Build **Arcadia**.
- [x] `MAP-71` DONE (Godot 4.3 `42/42` V4 QA verified) — Build **Rugare**.
- [x] `MAP-72` DONE (Godot 4.3 `42/42` V4 QA verified) — Build **Kambuzuma**.
- [x] `MAP-73` DONE (Godot 4.3 `42/42` V4 QA verified) — Build **Mufakose**.
- [x] `MAP-74` DONE (Godot 4.3 `42/42` V4 QA verified) — Build **Bluff Hill**.
- [x] `MAP-75` DONE (Godot 4.3 `42/42` V4 QA verified) — Build **Gunhill**.
- [x] `MAP-76` DONE (Godot 4.3 `42/42` V4 QA verified) — Build **Mount Hampden**.
- [x] `MAP-77` DONE (Godot 4.3 `42/42` V4 QA verified) — Verify the complete assembled map (`v4_full_qa_test.gd` — `42/42` pass).

- [/] `MAP-78` **Toji claimed** (`agent/toji/MAP-78`) — Assemble the whole map in a playable Godot scene; start with verified terrain. MAP-42 owns shared streaming/seams; MAP-78 owns playable scene assembly.

## PHASE 2 (LOCKED — WAIT FOR PHASE 1 VERIFICATION AND OWNER SIGN-OFF)
- [ ] `SYS-01` **Player Movement, Camera & Character Switching** (solo + 2-player co-op: Munashe/Jeremy & Tariro)
- [ ] `SYS-02` **Zimbabwe Vehicle Fleet** (`assets/vehicles/` — user-approved `.glb` cars + enter/exit car logic)
- [ ] `SYS-03` **Weapons & Combat System** (grounded gunplay, cover, aiming, co-op cover/revive)
- [ ] `SYS-04` **NPCs, Street Vendor AI & Traffic AI** (user-approved pedestrian crowds, kombi/street traffic, vendors)
- [ ] `SYS-05` **Civic Dynamics & Emergency Services** (power/water utility loops, load-shedding states, ZRP/emergency response)
- [ ] `SYS-06` **Main Characters** (finalize likeness, rig, and import `.glb` for Jeremy/Munashe, Tariro, Gary)

---

## PHASE 3 (LOCKED — DO NOT CLAIM UNTIL PHASE 2 IS `[x] DONE`)
- [ ] `MIS-01` **Opening Mission:** Kombi ride into town, screen replacement haggle, phone delivery, cousin's call.
- [ ] `MIS-02` **Dinner Rescue Mission:** Asymmetric inside/outside co-op investigation + rescue shootout.
