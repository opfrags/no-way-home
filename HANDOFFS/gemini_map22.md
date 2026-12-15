# Handoff Note — `MAP-22` (Mabvuku, Tafara & Epworth District)

- **Agent:** `gemini`
- **Branch:** `agent/gemini/MAP-22`
- **Status:** Finished, verified (GLB headers/chunks/buffers + OSM JSON bbox/schema), ready for Godot smoke test & merge

## Built (Strictly Within `MAP_CONTRACT.md` & Blender-First Pipeline)
- `data/osm/mabvuku_tafara_epworth.json` — Real Harare coordinates (`"zone": "mabvuku_tafara_epworth"`, `"origin": [-17.8292, 31.0522]`, `"bbox": [-17.9120, -17.8250, 31.1350, 31.2150]`) covering Mutare Road East, Mabvuku Drive, Tafara Way, Chiremba Road East, Delport Road East, and Donnybrook Road, plus Mabvuku Shopping Centre, Tafara Shopping Centre, Epworth Balancing Rocks Visitor Centre, Donnybrook Raceway Clubhouse, Mabvuku Police Station, and Epworth Domboramwari Shops.
- `assets/blender/mabvuku_tafara_epworth/build_mabvuku_landmarks.py` — Commented headless Blender (`bpy`) generator script exporting both hero `.glb` landmarks (`1 unit = 1m`, `+Y` up on glTF export, PBR Principled BSDF materials).
- `assets/blender/mabvuku_tafara_epworth/chiremba_balancing_rocks.glb` — Validated binary glTF 2.0 hero landmark (iconic Chiremba Balancing Rocks granite kopje stack — sculpted multi-boulder granite monument on terraced kopje base; 3 PBR granite/lichen materials).
- `assets/blender/mabvuku_tafara_epworth/mabvuku_community_hall.glb` — Validated binary glTF 2.0 hero landmark (eastern Harare red-brick community hall with corrugated gable roof and covered veranda; 3 PBR materials).
- `scenes/zones/mabvuku_tafara_epworth/mabvuku_tafara_epworth.tscn` — Native `ZoneRoot` scene wired to `res://scripts/map/zone_root.gd` and `res://scenes/world/generic_shop_interior.tscn` with 4 enterable landmarks (Mabvuku Shopping Centre, Tafara Shopping Centre, Epworth Balancing Rocks Visitor Centre, Epworth Domboramwari Shops) and child `MabvukuTafaraEpworthDressing`.
- `scenes/zones/mabvuku_tafara_epworth/mabvuku_tafara_epworth_dressing.gd` — Commented Godot 4.3 script instancing both `.glb` landmarks via `HarareGeo.to_world(lat, lon)` with Layer 1 `StaticBody3D` collision, `visibility_range_end = 900.0`, and `"harare_streetlights"` along Mutare Road East, Mabvuku Drive, and Chiremba Road East.
- `HANDOFFS/gemini_map22.md` — This handoff note.

## Regenerate in Blender (Optional Artist Sculpt/Edit Pass)
```bash
blender --background --python assets/blender/mabvuku_tafara_epworth/build_mabvuku_landmarks.py
```

## Verification Commands for Integrator (Godot 4.3 Headless)
```bash
$GODOT --headless --path . --import
$GODOT --headless --path . res://tests/zone_smoke_tests.tscn
$GODOT --headless --path . res://tests/core_tests.tscn
```
