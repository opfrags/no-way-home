# No Way Home — Shared Task Board (Harare Only)

> **STRICT AGENT DIRECTIVE:** Every agent directed to this repository MUST claim and complete tasks in **Phase 1 (Full Harare Map)** before touching anything in Phase 2 or Phase 3. Mark claimed tasks `[/]` with your agent name, commit with full code comments + obsolete-file cleanup, and log every handoff in `HANDOFF_LOG.md`.

---

## PHASE 1 (ACTIVE — PRIORITY #1: ALL AGENTS WORK HERE FIRST)
### Full Harare Map: Terrain, Road Network, Zones & Enterable Buildings
- [ ] **1. Unified Harare Terrain & Road Network Foundation:**
  - Lock unified world scale and terrain heightmap across all zones (aligned to the ~199,000 Harare road segments dataset) with zero seam gaps or height steps.
  - Replace temp road blocks with modular asphalt, curbs, intersections/roundabouts, Harare road markings, drainage ditches, and zone streaming triggers.
- [ ] **2. Central Harare CBD** (`scenes/zones/central_harare/` — 36 sectors · 685 outlines · 145 roads):
  - Import & place the 11 Blender architecture studies (National Gallery, Social Security Centre, Reserve Bank, Mapondera Building, Sacred Heart Cathedral, PGHQ House, Old Mutual Centre, Holiday Inn Harare + remaining 3).
  - Place & finish the 6 New Central Frontages (Causeway, New Ambassador Hotel, The Herald, Runhare street/north views, 101 Samora Machel).
  - Connect **Eastgate Centre / Market** and **Fourth Street** (kombi rank + near/distant cuts) to the playable CBD road grid.
  - Replace remaining CBD temp blockouts by street frontage and delete obsolete placeholder files.
- [ ] **3. Highlands Park & Ridgeway** (`scenes/zones/highlands_park/`, `scenes/zones/ridgeway/`):
  - Import Highlands Park Phase 2 canopy, Cafe Nush, Design Quarter, and Pick n Pay court/threshold; make Pick n Pay fully enterable (solo + co-op) and verify Ocean Basket placement.
  - Replace the 138 Highlands Park and 12 Ridgeway temp blockouts with finished retail blocks, residential compounds (durawalls, gates, driveways), street props, and jacaranda/msasa foliage.
- [ ] **4. Full Harare District Expansion (Real References · Enterable Landmarks):**
  - [ ] **Mbare** (Mbare Musika, bus/kombi rank, high-density blocks & markets)
  - [ ] **Westgate** (shopping complex & surrounding road network)
  - [ ] **Borrowdale** (Sam Levy's Village & residential suburbs)
- [/] **5. Reusable Enterable Building & Doorway System (Solo + Local Co-op):** — *Hermes: `Doorway` + `InteriorZone` complete and headless-tested (per-player occupancy, interior only unloads when the last player leaves), plus the solo/co-op walking harness and first enterable interior. Remaining: apply it to every priority building as each zone lands, and verify occlusion/LOD/FPS in-editor.*
  - Ensure all priority Harare buildings are walkable in-and-out in Godot 4 (solo and 2-player co-op) with lighting, collision, occlusion culling, and LODs verified at target FPS.

---

## PHASE 2 (LOCKED — DO NOT START UNTIL PHASE 1 FULL MAP IS 100% DONE)
### Core Base-Game Systems & Harare Simulation
- [ ] **Player Movement, Camera & Character Switching:** Finalize solo character switching + 2-player co-op between Player 1 (Munashe/Jeremy) and Player 2 (Tariro).
- [ ] **Zimbabwe Vehicle Fleet (`assets/vehicles/`):** Source user-approved `.glb` cars from `VEHICLES_MANIFEST.md` (HiAce kombi, Honda Fit, Hilux, Aqua, Demio, Vitz, Mark X, etc.) and wire to `scripts/vehicles/zim_vehicle_controller.gd` + enter/exit car logic.
- [ ] **Weapons & Combat System:** Grounded gunplay, cover, aiming, and co-op cover/revive mechanics.
- [ ] **NPCs, Street Vendor AI & Traffic AI:** Pedestrian crowds (only user-approved assets), kombi/street traffic behavior, and market/vendor routines.
- [ ] **Civic Dynamics & Emergency Services:** Harare power/water utility loops (e.g., load-shedding lighting states) and ZRP / emergency response logic.
- [ ] **Main Characters:** Finalize likeness, rig, and import `.glb` models for Jeremy/Munashe, Tariro, and Gary.

---

## PHASE 3 (LOCKED — DO NOT START UNTIL PHASE 2 BASE GAME IS 100% DONE)
### Campaign Missions
- [ ] **Opening Mission:** Kombi ride into town, screen replacement haggle, phone delivery, and cousin's call.
- [ ] **Dinner Rescue Mission:** Asymmetric inside/outside co-op investigation + rescue shootout.
