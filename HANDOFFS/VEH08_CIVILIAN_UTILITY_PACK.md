# VEH-08 Handoff — Harare Civilian & Utility Traffic Pack

- **Task ID**: `VEH-08`
- **Project**: *No Way Home* (`opfrags/no-way-home`)
- **Engine**: Godot 4.3 Forward+ (strict-typed GDScript)
- **Locale**: 100% Harare, Zimbabwe
- **Date**: 2026-12-18

## Staged Deliverables

All deliverables are staged under `/working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d/intermediate/batch3_staged/VEH-08/` mirroring repository paths:

| Repo Path | Description |
| :--- | :--- |
| `assets/blender/vehicles/veh08_civilian_utility_pack/build_veh08_traffic_pbr.py` | Procedural Blender 3.4.1 Python script generating all 5 Harare vehicles with multi-station lofted `bmesh` bodies, wheel wells, Poly Haven CC0 1K PBR shaders, PIL-generated Harare plates/decals, GLB export, and Cycles `960x540` preview render. |
| `assets/models/vehicles/veh08_civilian_utility_pack_pbr.glb` | Exported glTF 2.0 binary pack containing the 5 grounded vehicle root hierarchies (`446` nodes, `421` meshes, `26` PBR materials, `18` embedded textures). |
| `assets/renders/veh08/preview_veh08_traffic_pack.png` | `960x540` Cycles preview render of all 5 vehicles on a Poly Haven `asphalt_02` road plinth. |
| `scenes/vehicles/veh08_civilian_utility_pack.tscn` | Godot 4.3 `Node3D` wrapper scene instancing `veh08_civilian_utility_pack_pbr.glb` with `Veh08TrafficPackController`. |
| `scripts/vehicles/veh08_traffic_pack_controller.gd` | Strict-typed GDScript (`class_name Veh08TrafficPackController`) providing catalog loading, vehicle isolation/spawning, weighted Harare traffic selection, wheel rotation, and utility beacon/headlight toggles. |
| `data/vehicles/veh08_civilian_utility_pack.json` | Vehicle metadata, Harare plate numbers, dimensions, spawn weights, traffic roles, and Poly Haven texture provenance. |
| `tests/test_veh08_civilian_utility_pack.gd` | Strict-typed GDScript unit test suite validating JSON schema, 100% Harare locale compliance, 5 vehicle root nodes, and controller API behavior. |
| `HANDOFFS/VEH08_CIVILIAN_UTILITY_PACK.md` | This handoff document. |

## Vehicle Roster

| ID | GLB Root Node | Role | Livery / Finish | Harare Plate |
| :--- | :--- | :--- | :--- | :--- |
| `toyota_vitz` | `VEH08_Toyota_Vitz` | Ex-Jap compact commuter hatchback | Silver-blue metallic | `AEG 4821` |
| `toyota_wish` | `VEH08_Toyota_Wish` | Ex-Jap 7-seater MPV/wagon hatchback | Deep maroon metallic | `AFJ 7392` |
| `zesa_utility_pickup` | `VEH08_ZESA_Utility_Pickup` | Power utility fault-response pickup | White single-cab, ZESA/ZETDC stripes & door decal, galvanized ladder rack, extension ladder, bed toolbox, amber lightbar | `ADZ 2048` |
| `city_of_harare_van` | `VEH08_City_of_Harare_Van` | Municipal works service van | White high-roof van, royal-blue/gold City of Harare decals, roof rack, amber beacon | `AEH 1104` |
| `zupco_commuter_bus` | `VEH08_ZUPCO_Commuter_Bus` | Public transit commuter bus | White/green/yellow Zimbabwe livery, `ZUPCO` banners, illuminated `HARARE CBD - CHITUNGWIZA` board, rooftop AC pod, dual rear wheels | `AFN 9012` (yellow commercial) |

## PBR Textures, Decals & Render Configuration

- **Poly Haven CC0 1K Textures** (`Diffuse`, `Rough`, `nor_gl`):
  - `asphalt_02` (preview road plinth)
  - `metal_plate` (utility racks, toolboxes, trim)
  - `rubber_tiles` (tires, mudflaps, bumpers)
  - `painted_metal_shutter` (subtle clearcoat/micro-surface variation on body panels)
- **PIL-Generated Harare Plates & Decals**:
  - Plates: `plate_vitz.png` (`AEG 4821`), `plate_wish.png` (`AFJ 7392`), `plate_zesa.png` (`ADZ 2048`), `plate_coh.png` (`AEH 1104`), `plate_zupco.png` (`AFN 9012`).
  - Livery decals: `zupco_side.png`, `zupco_dest.png`, `zesa_door.png`, `coh_side.png`.
- **Blender Cycles Preview Settings**:
  - `blender -b -t 2`
  - `1k` PBR maps, `world.cycles.sampling_method = "MANUAL"`, `sample_map_resolution = 128`, `use_denoising = False`, `samples = 16`, `max_bounces = 3`, `960x540` RGBA PNG.

## Visual QA & Verification Summary

- **Iterative Visual Inspection (`preview_veh08_traffic_pack.png`)**:
  - Corrected windshield tilt orientations and offset windshields flush/proud of lofted A-pillars.
  - Lowered cowl `z_roof` on `VEH08_Toyota_Vitz` (`0.91m`) and `VEH08_Toyota_Wish` (`0.94m`) and nudged `ZUPCO_DestBoard` (`y = 4.89m, z = 2.70m`) to eliminate mesh intersection.
  - Final inspection confirmed all 5 vehicles are cleanly framed, properly proportioned, grounded at `z = 0.0` on the asphalt plinth with zero floating or clipping, and display legible Harare plates and ZUPCO/ZESA/City of Harare decals.
- **Asset & Schema Checks**:
  - `veh08_civilian_utility_pack_pbr.glb`: Valid glTF 2.0 binary (`b'glTF'`, v2), exact 5 root nodes (`VEH08_Toyota_Vitz`, `VEH08_Toyota_Wish`, `VEH08_ZESA_Utility_Pickup`, `VEH08_City_of_Harare_Van`, `VEH08_ZUPCO_Commuter_Bus`).
  - `preview_veh08_traffic_pack.png`: Valid `960x540` RGBA PNG.
  - `data/vehicles/veh08_civilian_utility_pack.json`: Valid JSON with all 5 vehicle entries and Harare-only metadata.
