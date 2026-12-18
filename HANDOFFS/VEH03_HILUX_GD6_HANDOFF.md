# VEH-03 — Syndicate White Toyota Hilux GD-6 Twin-Cab Handoff

- **Date:** 2026-12-18
- **Project:** *No Way Home* (Harare, Zimbabwe — Godot 4.3 + Blender PBR)
- **Vehicle ID:** `veh03_hilux_gd6` (Task `VEH-03`)
- **Faction:** Syndicate Enforcement / Shadow Heat Pursuit
- **Base Reference:** Toyota Hilux 2.8 GD-6 Double-Cab (8th Gen Facelift) — 5.325 m × 1.855 m × 1.815 m, 3.085 m wheelbase, Harare Artav-style matte-black steel bull-bar, roll-bar, side steps, and Zimbabwe registration plates (`AFB 4821`).

## Deliverables Created

| Category | Exact Path |
| :--- | :--- |
| Research & References | `assets/references/VEH-03/references.md` |
| Blender Builder Script | `assets/blender/vehicles/veh03_hilux/build_veh03_hilux.py` |
| Generated Plate Textures | `assets/textures/veh03_hilux/zim_plate_front_diff.png`, `assets/textures/veh03_hilux/zim_plate_rear_diff.png` |
| Exported PBR GLB Model | `assets/models/vehicles/veh03_hilux_gd6_pbr.glb` |
| Cycles Preview Renders (1280×720) | `assets/renders/veh03/veh03_hilux_hero_3q.png`, `assets/renders/veh03/veh03_hilux_rear_fuelflap_detail.png` |
| Godot 4.3 Vehicle Scene | `scenes/vehicles/veh03_hilux_gd6.tscn` |
| Godot 4.3 Controller Script | `scripts/vehicles/veh03_hilux_gd6_controller.gd` |
| Vehicle Data Manifest | `data/vehicles/veh03_hilux_gd6.json` |
| Headless Test Suite | `tests/test_veh03_hilux_gd6.gd` |

## 3D PBR Asset Audit (`veh03_hilux_gd6_pbr.glb`)

- **File Size:** `15,396,088` bytes (14.68 MB, glTF 2.0 binary — < 15 MB)
- **Geometry:** `9` meshes, `262,260` evaluated triangles (real artist-modeled Toyota Hilux base mesh preserved intact + Syndicate chrome nudge/bull-bar, spotlights, Zimbabwe `AFB 4821` plates, and aligned `Hilux_FuelFlap_Interactable`)
- **Materials & Textures:** `29` exported PBR materials, `87` embedded images, **`0` untextured materials** — every material packs verified `baseColorTexture`, `metallicRoughnessTexture`, and `normalTexture` maps inside the GLB.
- **Key Articulated Node:** `Hilux_FuelFlap_Interactable` (hinged left-rear quarter-panel door over `Hilux_FuelFlap_PocketAndCap` for sabotage gameplay).

## Godot 4.3 Architecture & Gameplay Hooks

1. **`scenes/vehicles/veh03_hilux_gd6.tscn` (`Veh03HiluxGD6` / `VehicleBody3D`):**
   - Attaches `scripts/vehicles/veh03_hilux_gd6_controller.gd` (extending `HarareVehicle`).
   - Includes 4 `VehicleWheel3D` nodes matching the 3.085 m wheelbase (`WheelFL`, `WheelFR`, `WheelRL`, `WheelRR`), `VisualMesh` instancing `veh03_hilux_gd6_pbr.glb`, `FuelFlapAnchor` + `FuelFlapInteractArea` (`Area3D`), twin `BullbarSpotLeft` / `BullbarSpotRight` (`SpotLight3D`), and `DriverSeat` / `PassengerSeat` (`Marker3D`).
2. **`scripts/vehicles/veh03_hilux_gd6_controller.gd` (`Veh03HiluxGd6Controller`):**
   - **Fuel-Flap Sabotage Hook:** `open_fuel_flap()`, `close_fuel_flap()`, `sabotage_fuel_tank(contaminant, actor_id)`, and `advance_sabotage_timer(delta)` articulate `Hilux_FuelFlap_Interactable`, require the flap to be open before sabotage, and stall the engine after `sabotage_stall_delay_s` (`8.0s`), emitting `fuel_flap_toggled`, `fuel_flap_sabotaged`, and `engine_stalled_by_sabotage`.
   - **Tier 1–3 Shadow Heat AI Pursuit State Machine:** Connects to `ShadowHeatDirector` (`tier_changed`, `air_gap_required`) and maps tiers to `PursuitMode`:
     - Tier 0 (`CLEAR`) → `IDLE` (parked / passive idle, bullbar spots off)
     - Tier 1 (`STATIC_SPOTTERS`) → `TIER1_SURVEILLANCE` (stationary tinted-glass surveillance, spots off)
     - Tier 2 (`SILENT_ZRP_BOXIN`) → `TIER2_SILENT_BOXIN` (silent cordon box-in, 78 km/h cap)
     - Tier 3+ (`VIPERS_SWEEP`) → `TIER3_VIPERS_SWEEP` (tactical RF-trace pursuit, 148 km/h cap, bullbar LED spots on; yields when `set_player_air_gap_mode(true)` is active)
     - Post-sabotage stall → `DISABLED_SABOTAGED`

## Verification

- **Headless Godot command** (run on a machine with Godot 4.3 installed):
  ```bash
  godot --headless --path . --script res://tests/test_veh03_hilux_gd6.gd
  ```
- **VM Audit Summary:** Because the Godot binary is not installed in this VM, all 12 deliverables were verified via Python binary glTF 2.0 inspection, 1280×720 PNG header checks, JSON parsing, `res://` cross-reference checks, and GDScript structural verification (`28/28` checks passed, `27` `_check(...)` test assertions in `tests/test_veh03_hilux_gd6.gd`).
