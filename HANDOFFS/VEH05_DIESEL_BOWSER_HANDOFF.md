# VEH-05 — 10,000L Diesel Bowser 6x4 (Mission M12) Handoff

**Asset ID:** `VEH-05`  
**Mission Supported:** `M12`  
**Date:** 2026-12-18  
**Reference Archetype:** Sinotruk HOWO NX 380 6x4 Cab-Over Diesel Tanker (`assets/references/VEH-05/ref_photos/diesel_bowser_truck.jpg`)  
**Status:** Real-Reference Automotive Rebuild complete & visually verified (not pushed to GitHub)

---

## 1. Deliverables Summary

| Deliverable | Path | Notes |
| :--- | :--- | :--- |
| **References** | `assets/references/VEH-05/references.md` | 1-to-1 `diesel_bowser_truck.jpg` visual audit, HOWO NX 380 6x4 specs, Harare Msasa fuel depot refs & SANS 10232-1 placarding |
| **Blender PBR Script** | `assets/blender/vehicles/veh05_diesel_bowser/build_veh05_diesel_bowser.py` | 1-to-1 6x4 cab-over tanker (`8.40m × 2.48m × 3.25m`), 4-bar charcoal grille, aero visor, steel mesh headlight cages, elliptical 10,000L tank, 10 heavy 10-lug wheels, rear ladder, catwalk & 3 bolted manhole hatches |
| **PBR GLB Model** | `assets/models/vehicles/veh05_diesel_bowser_pbr.glb` | 410 mesh objects, 14,120 verts, 11,643 polys, 19 packed CC0 PBR materials (`0` untextured), 7.46 MB |
| **Hero 3/4 Render** | `assets/renders/veh05/veh05_diesel_bowser_hero_3q.png` | Cycles 1280×720 denoised daylight preview on weathered industrial tarmac (also copied to `artifacts/file_generation/ttl=63d/output/`) |
| **Ladder & Catwalk Render** | `assets/renders/veh05/veh05_diesel_bowser_ladder_catwalk.png` | Cycles 1280×720 close-up of rear ladder, UN 1202 placards, perforated catwalk & 3 bolted manhole hatches (also copied to `artifacts/file_generation/ttl=63d/output/`) |
| **Comparison Board** | `/working_dir/c_91e53ae3b5b36bac/artifacts/file_generation/ttl=63d/output/ref_comparison_VEH05.png` | Side-by-side `diesel_bowser_truck.jpg` vs 3D PBR Rebuild (`2004×750`) |
| **Godot Scene** | `scenes/vehicles/veh05_diesel_bowser.tscn` | `VehicleBody3D` (`collision_mask = 5`), 6 `VehicleWheel3D` (6x4 tandem), `RearLadderClimbArea`, `TopCatwalkHatchArea`, lights |
| **Vehicle Controller** | `scripts/vehicles/veh05_diesel_bowser_controller.gd` | Extends `ZimVehicleController`; rear ladder climb hooks + M12 hatch sabotage state machine |
| **Vehicle Manifest** | `data/vehicles/veh05_diesel_bowser.json` | 6x4 dimensions (`8.40 × 2.48 × 3.25m`), 10 wheels, 3 manhole hatches, M12 sockets & signals |
| **Unit / Smoke Test** | `tests/test_veh05_diesel_bowser.gd` | Headless Godot 4.3 test for manifest, scene, ladder climb, hatch sabotage & M12 signals |

---

## 2. Mission M12 Integration Contract

- **Rear Ladder Ingress:**
  - `RearLadderClimbArea` (`Area3D`) at `(0.52, 1.60, 4.16)` detects actors approaching the rear steel access ladder.
  - Call `start_ladder_climb(actor)` → `finish_ladder_climb(actor)` (places actor at `CatwalkTopMarker` `(0.18, 2.68, 3.35)` and emits `ladder_climb_completed`). Call `exit_ladder_climb(actor)` to return to `LadderBottomMarker` `(0.52, 0.15, 4.55)`.
- **Top Catwalk Sabotage Objective (Middle Hatch #2 of 3):**
  - `TopCatwalkHatchArea` (`Area3D`) at `(0.0, 2.86, 1.28)` + `M12_SabotageHatchSocket` (`Marker3D`) at `(0.0, 2.80, 1.28)` aligned to `Manhole_02_M12_SabotageMainHatch_HatchLid`.
  - State machine: `HatchState.LOCKED` → `open_catwalk_hatch(actor)` → `HatchState.OPEN` → `sabotage_catwalk_hatch(actor, payload_id)` → `HatchState.SABOTAGED`.
  - Emits `catwalk_hatch_sabotaged(actor, payload_id)` and `m12_diesel_bowser_sabotaged(bowser, actor, payload_id)`, sets `diesel_contaminated = true`, disables engine propulsion (`engine_disabled = true`), and enables the roof amber hazard beacon.

---

## 3. Verification Command (Godot 4.3)

```bash
godot --headless --path . --script res://tests/test_veh05_diesel_bowser.gd
```
Expected output: `ALL_VEH05_CHECKS_PASSED` (exit code `0`).
