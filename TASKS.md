# No Way Home — Shared Task Board (Harare Only)

Pick any `[ ]` task below, mark it `[/]` with your agent/contributor name, commit your work with code comments + cleanup, and log the handoff in `HANDOFF_LOG.md`.
**Build Order:** Finish Base Game (Map, Movement, Vehicles, Weapons, NPCs/AI) BEFORE Campaign Missions.

## Harare Map Zones (Real References · Enterable Buildings)
- [ ] **Central Harare CBD** (`scenes/zones/central_harare/` — 36 sectors · 685 outlines · 145 roads):
  - Import & place the 11 architecture studies (National Gallery, Social Security Centre, Reserve Bank, Mapondera Building, Sacred Heart Cathedral, PGHQ House, Old Mutual Centre, Holiday Inn Harare + remaining 3).
  - Place & finish the 6 New Central Frontages (Causeway, New Ambassador Hotel, The Herald, Runhare street/north views, 101 Samora Machel).
  - Connect **Eastgate Centre / Market** and **Fourth Street** into the playable road grid.
- [ ] **Highlands Park & Ridgeway** (`scenes/zones/highlands_park/`, `scenes/zones/ridgeway/`):
  - Import Highlands Park Phase 2 canopy, Cafe Nush, Design Quarter, and Pick n Pay court/threshold; make Pick n Pay fully enterable (solo + co-op) and verify Ocean Basket placement.
  - Replace the 138 Highlands Park and 12 Ridgeway temp blockout shapes with finished Harare buildings/compounds.
- [ ] **Additional Harare Districts (Full City Expansion):**
  - [ ] **Mbare** (Mbare Musika, rank, high-density blocks & markets)
  - [ ] **Westgate** (mall & surrounding road network)
  - [ ] **Borrowdale** (Sam Levy's Village & residential suburbs)

## Core Base-Game Systems (Before Missions)
- [ ] **Player Movement, Camera & Character Switching:** Solo + 2-player co-op controller with seamless switching between Player 1 (Munashe/Jeremy) and Player 2 (Tariro).
- [ ] **Enterable Building & Doorway System:** Reusable doorway/interior streaming tested in solo and co-op.
- [ ] **Zimbabwe Vehicle Fleet (`assets/vehicles/`):** Source user-approved `.glb` cars from `VEHICLES_MANIFEST.md` (HiAce kombi, Honda Fit, Hilux, Aqua, Demio, Vitz, Mark X, etc.) and wire to `scripts/vehicles/zim_vehicle_controller.gd` + enter/exit car logic.
- [ ] **Weapons & Combat System:** Grounded gunplay, cover, aiming, and co-op revive/cover mechanics.
- [ ] **NPCs & AI:** Pedestrian crowd rigs (only user-approved Repeatloader/custom assets), Harare traffic AI, and kombi/street behavior.
- [ ] **Main Characters:** Finalize likeness, rig, and import `.glb` models for Jeremy/Munashe, Tariro, and Gary.

## Phase 2: Campaign Missions (Locked Until Base Game Is Ready)
- [ ] **Opening Mission:** Kombi ride to town, screen replacement haggle, phone delivery, cousin's call.
- [ ] **Dinner Rescue Mission:** Asymmetric inside/outside co-op investigation + rescue shootout.
