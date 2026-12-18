# VEH-01 — Hero Honda Fit Real-Artist-Mesh Handoff

**Date:** 2026-12-18  
**Project:** No Way Home (Harare, Zimbabwe) — Godot 4.3 + Blender 5.0 PBR  
**Task ID:** `VEH-01`  
**Status:** Upgraded to **real artist-modeled Honda Fit mesh** (`/dev/shm/real_cars_cache/honda-fit.glb`, CC-BY 4.0) with Harare hero customizations — compact PBR GLB exported & audited (`3.65 MB`, `0` untextured materials), 2 denoised Blender 5.0 Cycles 1280×720 previews + Reference Comparison Board visually verified, Godot 4.3 headless suite green (`46/46 PASS`).

---

## 1. Deliverables & Preview Paths

| Category | Exact Path |
| :--- | :--- |
| **Real Reference Photo** | `assets/references/VEH-01/ref_photos/honda_fit_ge6.jpg` |
| **References & CC-BY Spec** | `assets/references/VEH-01/references.md` |
| **Blender 5.0 PBR Builder** | `assets/blender/vehicles/veh01_honda_fit/build_veh01_honda_fit.py` |
| **Packed PBR GLB** | `assets/models/vehicles/veh01_honda_fit_pbr.glb` (`3.65 MB`) |
| **CC0 PBR Textures** | `assets/textures/veh01_honda_fit/` (`champagne_paint`, `brushed_alloy`, `dark_metal_trim`, `cracked_leather_dash`, `seat_fabric`, `tire_tread`, `emp_copper_metal`, `trunk_carpet`, `zim_plate`) |
| **Hero 3/4 Cycles Preview** | `assets/renders/veh01/veh01_honda_fit_hero_3q.png` + `/working_dir/c_91e53ae3b5b36bac/artifacts/file_generation/ttl=63d/output/veh01_honda_fit_hero_3q.png` |
| **Cabin + EMP Detail Preview** | `assets/renders/veh01/veh01_honda_fit_cabin_emp_detail.png` + `/working_dir/c_91e53ae3b5b36bac/artifacts/file_generation/ttl=63d/output/veh01_honda_fit_cabin_emp_detail.png` |
| **Reference Comparison Board** | `/working_dir/c_91e53ae3b5b36bac/artifacts/file_generation/ttl=63d/output/ref_comparison_VEH01.png` |
| **Godot 4.3 Scene** | `scenes/vehicles/veh01_honda_fit.tscn` |
| **Godot 4.3 Controller** | `scripts/vehicles/veh01_honda_fit_controller.gd` (`class_name Veh01HondaFitController extends ZimVehicleController`) |
| **Vehicle Data Manifest** | `data/vehicles/veh01_honda_fit.json` |
| **Automated Headless Test** | `tests/test_veh01_honda_fit.gd` |
| **Handoff Doc** | `HANDOFFS/VEH01_HONDA_FIT_HANDOFF.md` |

---

## 2. Real Artist-Mesh Geometry & PBR Audit (`veh01_honda_fit_pbr.glb`)

- **Base Mesh:** Real artist-modeled Honda Fit hatchback mesh (`honda-fit.glb`, CC-BY 4.0 — preserved completely intact with curved fenders, multi-reflector headlights, honeycomb fog grilles, chrome Honda "H" emblem, tinted glass, full interior cabin, and wheels).
- **Normalized Metric Scale (1:1):** Length **`3.900 m`** (`Y: -1.950` to `+1.950`), Width **`1.950 m`** (incl. mirrors), Height **`1.635 m`** (incl. roof antenna), centered at `X = 0, Y = 0`, tires resting cleanly on `Z = 0.000`.
- **Orientation:** Front faces `+Y` in Blender (`-Z` forward in Godot 4.3 `ZimVehicleController`).
- **Mesh Objects:** **`493`**
- **Total Triangles:** **`78,413`**
- **Total PBR Materials:** **`48`** (100% packed image textures; `53` packed images)
- **Untextured Materials:** **`0`**
- **Exported GLB Size:** **`3.65 MB`** (JPEG-compressed PBR textures, well under 15 MB limit)
- **Harare Hero Customizations Mounted ON TOP of Real Mesh:**
  - **Champagne-Silver Metallic (`YR-578M`) Clearcoat PBR** on body shell (`Color_L02`), CC0 rubber tire tread PBR on tires (`tire1`), glossy tinted automotive glass clearcoat, and compact CC0 micro-grain swatch textures on every remaining material.
  - **Authentic Zimbabwe Golden-Yellow License Plates (`AEI 3475`)** raycast-mounted flush on front bumper (`Fit_ZimPlate_Front_AEI3475`) and rear tailgate (`Fit_ZimPlate_Rear_AEI3475`).
  - **Toggleable Hood-Mounted EMP Coil (`HoodEMPCoil`)** raycast-aligned to exact hood slope (`-17.5°`): bolted gunmetal baseplate, wound copper toroidal coil (`EMPCoilCore`), twin cyan emissive status rings (`EMPCoilGlowRing_L`, `EMPCoilGlowRing_R`, `EMP_CrownGlowRing`), red kill-switch relay box, and dual braided power harnesses routed cleanly into the windshield cowl.

---

## 3. Godot 4.3 Verification

```bash
godot --headless --path . --script res://tests/test_veh01_honda_fit.gd
```

**Result:** **`VEH01_HONDA_FIT_TESTS_OK (46 passed, 0 failed)`**
