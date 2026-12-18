# VEH-07 Specialty Vehicles Pack — Handoff

- **Project**: `opfrags/no-way-home` (*No Way Home*, Godot 4.3 Forward+, 100% Harare, Zimbabwe)
- **Date**: 2026-12-18
- **Status**: Staged & visually verified (zero clipping, zero floating)

## Included Vehicles

1. **Mdhara Chibwe's 1978 Peugeot 504 (`Veh07_Peugeot504`)**
   - Vintage Harare saloon: weathered cream roof & bonnet over faded sky-blue lower body, full-width chrome wrap-around bumpers with rubber overriders, Zimbabwe front plate, wide black slatted grille with chrome trim, trapezoidal headlamps + amber signals, wheel arches, chrome hubcaps, RHD dashboard/steering wheel, and visible tan leather front & rear bench seats.
   - Dimensions: `1.91m W × 4.67m L × 1.488m H` (`55` submeshes, `4,996` tris).
   - Scene: `scenes/vehicles/veh07_peugeot_504.tscn`

2. **Syndicate Armored Van (`Veh07_ArmoredVan` — M23 Bullion Carrier)**
   - Heavy slate armored CIT truck/van with Syndicate gold flank stripe, dark ballistic windshield & side gunports, blue roof strobe lightbar, armored roof HVAC pod, dual rear wheels, running boards, bullbar front bumper, and rear vault lock bar.
   - Dimensions: `2.68m W × 6.36m L × 2.66m H` (`46` submeshes, `5,232` tris).
   - Scene: `scenes/vehicles/veh07_armored_van.tscn`

3. **Airport Cargo Forklift (`Veh07_CargoForklift` — M10 RGM Airport)**
   - Industrial safety-yellow counterweight chassis, twin-stage black mast with chrome hydraulic cylinders, forged tapered steel forks at `0.04m` tarmac clearance, ROPS overhead guard cage, amber roof beacon, front work floodlights, operator seat, steering column, and 3 hydraulic levers.
   - Dimensions: `1.54m W × 3.74m L × 2.33m H` (`48` submeshes, `4,364` tris).
   - Scene: `scenes/vehicles/veh07_cargo_forklift.tscn`

4. **Lake Chivero Boat (`Veh07_ChiveroBoat` — M16)**
   - 5.5m flared V-hull fiberglass motorboat in white gelcoat & teal hull band, low-profile stainless bow rails, swept wrap-around tinted windshield, starboard helm console & wheel, tan front swivel & rear bench seats, and transom-mounted black outboard motor with 3-blade propeller.
   - Dimensions: `1.96m W × 5.50m L × 1.20m H` (`25` submeshes, `1,450` tris).
   - Scene: `scenes/vehicles/veh07_chivero_boat.tscn`

## PBR & Asset Pipeline

- **Blender Builder**: `assets/blender/vehicles/veh07_specialty_pack/build_veh07_specialty_pbr.py`
- **Exported GLB**: `assets/models/vehicles/veh07_specialty_pack_pbr.glb` (`18.29 MB`, 1K CC0 PBR maps embedded)
- **Preview Render**: `assets/renders/veh07/preview_veh07_specialty_pack.png` (`960×540`, Cycles CPU 16 samples, max bounces 3, manual world sampling res 128, `-t 2`)
- **Poly Haven CC0 1K Textures Used**: `metal_plate`, `rusty_metal_02`, `blue_metal_plate`, `asphalt_02`, `brown_leather`, `plaster_grey_04`, `corrugated_iron`

## GDScript & Testing

- **Controller**: `scripts/vehicles/veh07_specialty_controller.gd` (strict-typed GDScript 4.3 `Veh07SpecialtyController` supporting RHD ground driving, M23 ballistic reduction + vault breach, M10 hydraulic fork clamping + pallet attach/detach, and M16 Lake Chivero buoyancy + propeller spin).
- **Manifest**: `data/vehicles/veh07_specialty_pack.json`
- **Headless Test Suite**: `tests/test_veh07_specialty_pack.gd` (`godot --headless --script res://tests/test_veh07_specialty_pack.gd`)

## Visual & Bounds Verification

- Verified `min_z = 0.0` on all 4 vehicle roots in Blender world bounds prior to export.
- Visually inspected `preview_veh07_specialty_pack.png` after spacing refinement (`>1.4m` clear asphalt between Peugeot 504 and Armored Van; fork tips at `0.04m` ground clearance; Lake Chivero Boat supported cleanly on preview timber cradle bunks). Zero clipping, zero floating.
