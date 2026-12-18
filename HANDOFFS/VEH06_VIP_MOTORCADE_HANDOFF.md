# VEH-06 — VIP & Government Motorcade Pack Handoff (Hard-Surface Real-Reference Rebuild)

**Date:** 2026-12-18  
**Project:** *No Way Home* (Harare, Zimbabwe) — Godot 4.3 + Blender PBR  
**Status:** Complete — Rebuilt from scratch with razor-sharp hard-surface automotive geometry (zero pill-shaped Subdivision Surface blobs), 100% packed CC0 PBR materials, visually inspected Cycles 1280×720 renders, and side-by-side reference comparison board.

---

## 1. Deliverables & Exact Paths
- **Real-World Reference Brief & Photo:**
  - `assets/references/VEH-06/references.md`
  - `assets/references/VEH-06/ref_photos/land_cruiser_300.jpg`
- **Blender Hard-Surface Automotive Builder & Packed PBR GLB:**
  - `assets/blender/vehicles/veh06_vip_motorcade/build_veh06_vip_motorcade.py`
  - `assets/models/vehicles/veh06_vip_motorcade_pbr.glb` (`12.84 MB`)
- **Cycles 1280×720 Preview Renders & Comparison Board:**
  - `assets/renders/veh06/veh06_vip_motorcade_lineup.png` (also copied to `/working_dir/c_91e53ae3b5b36bac/artifacts/file_generation/ttl=63d/output/veh06_vip_motorcade_lineup.png`)
  - `assets/renders/veh06/veh06_viper_lc300_closeup.png` (also copied to `/working_dir/c_91e53ae3b5b36bac/artifacts/file_generation/ttl=63d/output/veh06_viper_lc300_closeup.png`)
  - `/working_dir/c_91e53ae3b5b36bac/artifacts/file_generation/ttl=63d/output/ref_comparison_VEH06.png`
- **Godot 4.3 Scene, Controller, Manifest & Automated Tests:**
  - `scenes/vehicles/veh06_vip_motorcade.tscn`
  - `scripts/vehicles/veh06_vip_motorcade_controller.gd`
  - `data/vehicles/veh06_vip_motorcade.json`
  - `tests/test_veh06_vip_motorcade.gd`

---

## 2. Hard-Surface Rebuild Highlights
- **Zero Subdivision Surface Blobs:** All 4 vehicles built via multi-station hard-surface lofting, tight angle-limited bevels (`0.010–0.015 m`), auto-smooth, weighted normals, and flat-planed glazing with flush individual A/B/C/D pillars.
- **Viper Matte-Black Toyota Land Cruiser 300 (`Viper_LC300_MatteBlack`):** Matched 1-to-1 to `land_cruiser_300.jpg` — boxy square-jawed vertical fascia, deep U-shaped center concave hood power-dome scoop, 4-bar horizontal silver/chrome grille with twin ribs & 3D Toyota oval emblem, concealed red/blue grille strobes, slim triple-LED headlights with glowing amber L-DRLs, vertical black ribbed side bumper intakes, corner foglamps with L-chrome surrounds, squared trapezoidal wheel arches, 20" machined 6-lug alloys exposing steel brake rotors & red calipers, `AFZ 0300` ZW plate, and separate M01 shortable rear-door child-lock relay panel (`ViperLC300_RearDoorChildLockRelay`).
- **Toyota Fortuner Escort SUV (`Escort_Fortuner_SUV`):** Sharp 2nd-gen Fortuner silhouette with upswept rear C-pillar window kick, trapezoidal mesh grille with chrome wing top & blue/red escort strobes, roof rails, 18" machined 6-lug alloys, `AFG 2840` plate.
- **Mercedes-Maybach S680 "Papa Gold" (`Maybach_SClass_PapaGold`):** Long-wheelbase 3-box flagship sedan in Obsidian Black over Kalahari/Champagne Gold metallic two-tone, 15-bar vertical-slat chrome grille, upright 3D hood star ornament, wide chrome B-pillar & window trim, 20" forged chrome monoblock dish alloys, `AGP 0001` plate.
- **Government Motorcade Escort Executive Sedan (`Govt_Motorcade_ExecSedan`):** Crisp dark-navy/black executive saloon with concealed grille strobes, twin blue/amber dashboard visor strobes, low-profile blue/red roof strobe bar, twin front fender diplomatic flagstaffs, 19" 10-spoke alloys, `GZW 0042` plate.

---

## 3. Verified Audit Counts
- **GLB File Size:** `12.84 MB`
- **Nodes:** `519` | **Meshes:** `514` | **Triangles:** `50,274`
- **Materials:** `26` | **Untextured Materials:** `0` (100% packed CC0 PBR Diffuse + Normal + Roughness)
- **Packed Images:** `21` | **Textures:** `78`
- **Required Root & Gameplay Hook Nodes Missing:** `0` (all 5 verified)
- **Godot Scene `res://` Missing Paths:** `0`
- **GitHub / Git Push:** Not executed (strictly local).

---

## Real Artist-Modeled Fleet Upgrade (2026-12-18)
Upgraded all four VEH-06 vehicles from procedural geometry to real artist-modeled CC-BY-4.0 Sketchfab meshes imported and assembled in Blender 5.0.1 (`assets/blender/vehicles/veh06_vip_motorcade/build_veh06_vip_motorcade.py`):
- **GLB Output:** `assets/models/vehicles/veh06_vip_motorcade_pbr.glb` (**17.92 MB** — under 20 MB budget)
- **Named Parent Empties:** `Viper_LandCruiser300` (4.98 m), `Escort_Fortuner` (4.79 m), `PapaGold_Maybach` (5.46 m), `Govt_Motorcade_Sedan` (5.18 m), plus `ViperLC300_RearDoorChildLockRelay`
- **GLB Audit:** `2,555` nodes | `1,104` meshes | `176` materials | `37` packed images | **`0` untextured materials**
- **Cycles 1280×720 Previews (Blender 5.0.1, OpenImageDenoiser ON, Physical Sky, Harare Asphalt):**
  - `assets/renders/veh06/veh06_vip_motorcade_lineup.png`
  - `assets/renders/veh06/veh06_viper_lc300_closeup.png`
  - Comparison board: `/working_dir/c_91e53ae3b5b36bac/artifacts/file_generation/ttl=63d/output/ref_comparison_VEH06.png`
- **Attributions:** Documented verbatim in `assets/references/VEH-06/references.md` (Section 6).
