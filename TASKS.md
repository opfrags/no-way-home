# No Way Home — Shared Task Board (Harare Only)

> **STRICT AGENT RULES:**
> 1. **Map First:** Every agent MUST work exclusively on **Phase 1 (Full Harare Map)** until all Phase 1 tasks are `[x] DONE`.
> 2. **Claim Before Working:** Check `TASK_LOCKS.json`, mark your chosen task `[/] CLAIMED by <agent> on branch agent/<agent>/<task-id>`, and commit the claim to `main` BEFORE starting work.
> 3. **No Stealing Unfinished Tasks:** If an agent stops mid-task, mark it `[!] LOCKED_INCOMPLETE`. **NO other agent may touch or auto-claim a `LOCKED_INCOMPLETE` task** without explicit owner approval.

### Status Legend
- `[ ] OPEN` — Available to claim (Phase 1 only right now)
- `[/] CLAIMED` — Actively owned by one agent on a dedicated branch (hands off)
- `[!] LOCKED_INCOMPLETE` — Started but unfinished; **strictly locked** (do not claim or overwrite)
- `[x] DONE` — Merged into `main`, tested in Godot 4, and obsolete files pruned

---

## PHASE 1 (ACTIVE — PRIORITY #1: ALL AGENTS WORK HERE FIRST)
### Full Harare Map: Terrain, Road Network, Zones & Enterable Buildings
- [ ] `MAP-01` **Unified Harare Terrain & Road Network Foundation** (`scenes/world/`):
  - Lock unified world scale and terrain heightmap across all zones (aligned to the ~199,000 Harare road segments dataset) with zero seam gaps or height steps.
  - Replace temp road blocks with modular asphalt, curbs, intersections/roundabouts, Harare road markings, drainage ditches, and zone streaming triggers.
- [ ] `MAP-02` **Central Harare CBD — 11 Core Landmarks** (`scenes/zones/central_harare/landmarks/`):
  - Import & place the 11 Blender architecture studies (National Gallery, Social Security Centre, Reserve Bank, Mapondera Building, Sacred Heart Cathedral, PGHQ House, Old Mutual Centre, Holiday Inn Harare + remaining 3) and prune temp shapes.
- [ ] `MAP-03` **Central Harare CBD — 6 New Frontages & Street Blocks** (`scenes/zones/central_harare/frontages/`):
  - Place & finish Causeway, New Ambassador Hotel, The Herald frontage, Runhare (street/north views), 101 Samora Machel, and surrounding CBD street frontages.
- [ ] `MAP-04` **Eastgate Centre, Eastgate Market & Fourth Street** (`scenes/zones/central_harare/eastgate_fourth_st/`):
  - Connect skewed exterior, market street frontage, Fourth Street near/distant cuts, and kombi rank directly onto the playable CBD road grid.
- [ ] `MAP-05` **Highlands Park Mall & Retail Block** (`scenes/zones/highlands_park/`):
  - Import Highlands Park Phase 2 canopy, Cafe Nush, Design Quarter, and Pick n Pay court/threshold; make Pick n Pay fully enterable (solo + co-op), verify Ocean Basket placement, and replace the 138 temp blockouts.
- [ ] `MAP-06` **Ridgeway Residential Zone** (`scenes/zones/ridgeway/`):
  - Replace the 12 temp blockout shapes with finished Harare residential compounds (durawalls, sliding gates, driveways, verges, foliage) connected cleanly to Highlands Park.
- [ ] `MAP-07` **Mbare District** (`scenes/zones/mbare/`):
  - Build Mbare Musika, bus/kombi rank, high-density blocks, and markets from real Harare references.
- [ ] `MAP-08` **Westgate District** (`scenes/zones/westgate/`):
  - Build Westgate shopping complex and surrounding road network from real Harare references.
- [ ] `MAP-09` **Borrowdale District** (`scenes/zones/borrowdale/`):
  - Build Sam Levy's Village and Borrowdale residential suburbs from real Harare references.
- [ ] `MAP-10` **Enterable Building & Doorway System (Solo + Local Co-op)** (`scripts/world/interiors/`):
  - Reusable doorway/interior streaming, lighting, collision, occlusion culling, and LOD verification across all priority Harare buildings.

---

## PHASE 2 (LOCKED — DO NOT CLAIM UNTIL ALL `MAP-01`..`MAP-10` ARE `[x] DONE`)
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
