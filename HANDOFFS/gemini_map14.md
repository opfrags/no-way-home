# Handoff Note — `MAP-14` (Waterfalls & RGM Airport Road District)

- **Agent:** `gemini`
- **Branch:** `agent/gemini/MAP-14`
- **Status:** Finished, verified (GLB headers/buffers + JSON schema), ready for Godot smoke test & merge

## Built (Strictly Within `MAP_CONTRACT.md` & Blender-First Pipeline)
- `data/osm/waterfalls_airport_road.json` — Real Harare coordinates for Joshua Mqabuko Nkomo Expressway (Airport Road), Simon Mazorodze Road, Seke Road, Masotsha Ndlovu Way, Parkway Drive, Delport Road, plus Parktown Shopping Centre, Zindoga Shopping Centre, Waterfalls Police Station, RGM Airport Terminal Concourse, Airport Road Fuel & Service Plaza, and Hatfield Freight Logistics Hangar.
- `assets/blender/waterfalls_airport_road/build_waterfalls_landmarks.py` — Headless Blender (`bpy`) generator script for hero landmarks.
- `assets/blender/waterfalls_airport_road/rgm_airport_control_tower.glb` — Verified glTF 2.0 binary hero landmark (34 m ATC tower, 8 primitives, 4 PBR materials).
- `assets/blender/waterfalls_airport_road/airport_road_welcome_arch.glb` — Verified glTF 2.0 binary hero landmark (22 m Airport Road gateway arch, 5 primitives, 3 PBR materials).
- `scenes/zones/waterfalls_airport_road/waterfalls_airport_road.tscn` — Native `ZoneRoot` scene wired to `res://scripts/map/zone_root.gd` and `generic_shop_interior.tscn` with 4 enterable landmarks.
- `scenes/zones/waterfalls_airport_road/waterfalls_airport_dressing.gd` — Commented Godot 4.3 script instancing both `.glb` landmarks with Layer 1 static collision, `visibility_range_end = 900.0`, and `"harare_streetlights"` along Airport Road.

## Regenerate in Blender (Optional Artist Sculpt/Edit Pass)
```bash
blender --background --python assets/blender/waterfalls_airport_road/build_waterfalls_landmarks.py
```

## Verification Command for Integrator
```bash
$GODOT --headless --path . --import
$GODOT --headless --path . res://tests/zone_smoke_tests.tscn
$GODOT --headless --path . res://tests/core_tests.tscn
```
