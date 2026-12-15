# Handoff Note — `MAP-23` (Southerton, Workington & Willowvale Industrial District)

- **Agent:** `gemini`
- **Branch:** `agent/gemini/MAP-23`
- **Status:** Finished, verified (GLB headers/chunks/buffers + OSM JSON bbox/schema), ready for Godot smoke test & merge

## Built (Strictly Within `MAP_CONTRACT.md` & Blender-First Pipeline)
- `data/osm/southerton_workington.json` — Real Harare coordinates (`"zone": "southerton_workington"`, `"origin": [-17.8292, 31.0522]`, `"bbox": [-17.8850, -17.8380, 31.0000, 31.0450]`) covering Lytton Road, Coventry Road, Simon Mazorodze Road North, Paisley Road, Highfield Road, and Gleneagles Road, plus Southerton Grain Silo Complex, Workington Industrial Foundry, Lochinvar Railway Yard Depot, Southerton Police Station, Southerton Shopping Centre, and Willowvale Motor Assembly Plant.
- `assets/blender/southerton_workington/build_southerton_landmarks.py` — Commented headless Blender (`bpy`) generator script exporting both hero `.glb` landmarks (`1 unit = 1m`, `+Y` up on glTF export, PBR Principled BSDF materials).
- `assets/blender/southerton_workington/southerton_grain_silos.glb` — Validated binary glTF 2.0 hero landmark (cluster of 4 cylindrical concrete grain silos with elevated conveyor headhouse and steel loading chute; 4 PBR materials).
- `assets/blender/southerton_workington/workington_foundry_hall.glb` — Validated binary glTF 2.0 hero landmark (sawtooth industrial warehouse with twin smokestacks and steel gantry crane bay; 3 PBR materials).
- `scenes/zones/southerton_workington/southerton_workington.tscn` — Native `ZoneRoot` scene wired to `res://scripts/map/zone_root.gd` and `res://scenes/world/generic_shop_interior.tscn` with 4 enterable landmarks (Southerton Shopping Centre, Southerton Police Station, Workington Industrial Foundry, Lochinvar Railway Yard Depot) and child `SouthertonWorkingtonDressing`.
- `scenes/zones/southerton_workington/southerton_workington_dressing.gd` — Commented Godot 4.3 script instancing both `.glb` landmarks via `HarareGeo.to_world(lat, lon)` with Layer 1 `StaticBody3D` collision, `visibility_range_end = 900.0`, and `"harare_streetlights"` along Lytton Road, Simon Mazorodze Road North, and Highfield Road.
- `HANDOFFS/gemini_map23.md` — This handoff note.

## Regenerate in Blender (Optional Artist Sculpt/Edit Pass)
```bash
blender --background --python assets/blender/southerton_workington/build_southerton_landmarks.py
```

## Verification Commands for Integrator (Godot 4.3 Headless)
```bash
$GODOT --headless --path . --import
$GODOT --headless --path . res://tests/zone_smoke_tests.tscn
$GODOT --headless --path . res://tests/core_tests.tscn
```
