# Handoff Note — `MAP-16` (Mabelreign & Marlborough District)

- **Agent:** `gemini`
- **Branch:** `agent/gemini/MAP-16`
- **Status:** Finished, verified (GLB headers/chunks/buffers + JSON bbox & schema), ready for Godot smoke test & merge

## Built (Strictly Within `MAP_CONTRACT.md` & Blender-First Pipeline)
- `data/osm/mabelreign_marlborough.json` — Real Harare coordinates (`origin: [-17.8292, 31.0522]`, `bbox: [-17.8050, -17.7520, 30.9850, 31.0320]`) for Lomagundi Road, Sherwood Drive, Salisbury Drive, Second Street Extension West, Marlborough Drive, Stortford Parade, and Ashdown Drive, plus Mabelreign Shopping Centre / Stortford Parade, Marlborough Civic Centre, Civic Centre Shopping Mall, Ashdown Park Shops, Mabelreign Police Station, and Emerald Hill School Complex.
- `assets/blender/mabelreign_marlborough/build_mabelreign_landmarks.py` — Commented headless Blender (`bpy`) generator script for both hero `.glb` landmarks with PBR Principled BSDF materials (`1 unit = 1 meter`, `+Y` up on glTF export).
- `assets/blender/mabelreign_marlborough/stortford_parade_arcade.glb` — Verified glTF 2.0 binary hero landmark (classic 1950s Harare colonnaded shopping arcade with terracotta pitched roof, covered walkway pillars, and signage fascia; 12 primitives, 4 PBR materials).
- `assets/blender/mabelreign_marlborough/marlborough_water_tower.glb` — Verified glTF 2.0 binary hero landmark (elevated cylindrical concrete municipal water tower on 6 braced support columns with perimeter catwalk; 30 primitives, 3 PBR materials).
- `scenes/zones/mabelreign_marlborough/mabelreign_marlborough.tscn` — Native `ZoneRoot` scene wired to `res://scripts/map/zone_root.gd` and `res://scenes/world/generic_shop_interior.tscn` with 4 enterable landmarks (Mabelreign Shopping Centre, Marlborough Civic Centre, Civic Centre Shopping Mall, Ashdown Park Shops) and child `MabelreignMarlboroughDressing`.
- `scenes/zones/mabelreign_marlborough/mabelreign_marlborough_dressing.gd` — Commented Godot 4.3 script instancing both `.glb` landmarks via `HarareGeo.to_world(lat, lon)` with Layer 1 `StaticBody3D` collision, `visibility_range_end = 900.0`, and `"harare_streetlights"` along Lomagundi Road and Sherwood Drive.

## Regenerate in Blender (Optional Artist Sculpt/Edit Pass)
```bash
blender --background --python assets/blender/mabelreign_marlborough/build_mabelreign_landmarks.py
```

## Verification Commands for Integrator (Godot Headless)
```bash
$GODOT --headless --path . --import
$GODOT --headless --path . res://tests/zone_smoke_tests.tscn
$GODOT --headless --path . res://tests/core_tests.tscn
```
