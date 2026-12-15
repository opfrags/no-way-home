# Handoff Note — `MAP-21` (Budiriro & Glen View District)

- **Agent:** `gemini`
- **Branch:** `agent/gemini/MAP-21`
- **Status:** Finished, verified (GLB headers/chunks/buffers + OSM JSON bbox/schema), ready for Godot smoke test & merge

## Built (Strictly Within `MAP_CONTRACT.md` & Blender-First Pipeline)
- `data/osm/budiriro_glen_view.json` — Real Harare coordinates (`"zone": "budiriro_glen_view"`, `"origin": [-17.8292, 31.0522]`, `"bbox": [-17.9350, -17.8750, 30.9150, 30.9780]`) covering Patrenda Way, Willowvale Road West, High Glen Road South, Budiriro 1 Drive, Glen View 8 Road, and Kambuzuma Road South, plus Glen View Area 8 Furniture Complex, Budiriro 1 Shopping Centre, Budiriro 4 Shops, Glen View 3 Shopping Centre, Budiriro Police Station, and Glen View Polyclinic.
- `assets/blender/budiriro_glen_view/build_budiriro_landmarks.py` — Commented headless Blender (`bpy`) generator script exporting both hero `.glb` landmarks (`1 unit = 1 meter`, `+Y` up on glTF export, PBR Principled BSDF materials).
- `assets/blender/budiriro_glen_view/glen_view_complex_hall.glb` — Validated binary glTF 2.0 hero landmark (large open-span artisan furniture workshop & market hall with sawtooth galvanized roof, concrete loading apron, and timber display racks; 4 PBR materials).
- `assets/blender/budiriro_glen_view/budiriro_civic_hall.glb` — Validated binary glTF 2.0 hero landmark (brick-and-plaster community civic hall with stepped entry portico and pitched roof; 3 PBR materials).
- `scenes/zones/budiriro_glen_view/budiriro_glen_view.tscn` — Native `ZoneRoot` scene wired to `res://scripts/map/zone_root.gd` and `res://scenes/world/generic_shop_interior.tscn` with 4 enterable landmarks (Glen View Area 8 Furniture Complex, Budiriro 1 Shopping Centre, Glen View 3 Shopping Centre, Budiriro Police Station) and child `BudiriroGlenViewDressing`.
- `scenes/zones/budiriro_glen_view/budiriro_glen_view_dressing.gd` — Commented Godot 4.3 script instancing both `.glb` landmarks via `HarareGeo.to_world(lat, lon)` with Layer 1 `StaticBody3D` collision, `visibility_range_end = 900.0`, and `"harare_streetlights"` along Patrenda Way, High Glen Road South, and Budiriro 1 Drive.
- `HANDOFFS/gemini_map21.md` — This handoff note.

## Regenerate in Blender (Optional Artist Sculpt/Edit Pass)
```bash
blender --background --python assets/blender/budiriro_glen_view/build_budiriro_landmarks.py
```

## Verification Commands for Integrator (Godot 4.3 Headless)
```bash
$GODOT --headless --path . --import
$GODOT --headless --path . res://tests/zone_smoke_tests.tscn
$GODOT --headless --path . res://tests/core_tests.tscn
```
