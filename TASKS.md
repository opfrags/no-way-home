# No Way Home — Shared Task Board (Harare Only)

Pick any `[ ]` task below, mark it `[/]` with your agent/contributor name, commit your work with code comments + cleanup, and log the handoff in `HANDOFF_LOG.md`.

## Zone 1: Central Harare (36 Sectors · 685 Building Outlines · 145 Road Lines)
- [ ] **Import & place the 11 Central Harare Blender architecture studies into Godot 4** (`scenes/zones/central_harare/`):
  - National Gallery
  - Social Security Centre
  - Reserve Bank
  - Mapondera Building
  - Sacred Heart Cathedral
  - PGHQ House
  - Old Mutual Centre
  - Holiday Inn Harare
  - Remaining 3 Central zone landmark studies
- [ ] **Place & finish the 6 New Central Frontages** with sidewalks, collision, and interiors:
  - Causeway
  - New Ambassador Hotel
  - The Herald frontage
  - Runhare (street view & north view)
  - 101 Samora Machel
- [ ] **Replace remaining CBD temporary blockout shapes** grouped by street frontage and delete obsolete placeholder meshes.

## Zone 2: Eastern Zone — Highlands Park & Ridgeway
- [ ] **Highlands Park Mall & Retail Block** (`scenes/zones/highlands_park/`):
  - Import Highlands Park Phase 2 canopy, Cafe Nush street-side study, Design Quarter study, and Public court / Pick n Pay study into Godot 4.
  - Convert the Pick n Pay threshold draft into a fully walkable, enterable building (tested in solo + local co-op).
  - Verify Ocean Basket storefront placement and replace the 138 temporary blockout shapes.
- [ ] **Ridgeway Residential Zone** (`scenes/zones/ridgeway/`):
  - Replace the 12 temporary blockout shapes with finished Harare residential compounds (durawalls, gates, driveways, verges) connected cleanly to Highlands Park.

## Zone 3: Detached Reference Zones (Integrate into Main Map)
- [ ] **Eastgate Centre & Eastgate Market:** Connect skewed exterior and street frontage studies to the playable Central Harare road grid.
- [ ] **Fourth Street:** Integrate near-cut and distant-cut blocks and connect playable routes / kombi rank.

## Systems: Vehicles, Characters & Interiors
- [ ] **Zimbabwe Vehicle Fleet (`assets/vehicles/`):** Source/de-badge `.glb` models from `VEHICLES_MANIFEST.md` (HiAce kombi, Honda Fit, Hilux, Aqua, Demio, Vitz, Mark X, etc.) and wire them to `scripts/vehicles/zim_vehicle_controller.gd`.
- [ ] **Enterable Building & Vehicle Enter/Exit System:** Build reusable doorway transition + car entry/exit scripts supporting solo and local 2-player co-op.
- [ ] **Characters (Jeremy, Tariro, Gary):** Finalize likeness against character sheets, rig, export `.glb`, and replace the Godot capsule placeholders.
