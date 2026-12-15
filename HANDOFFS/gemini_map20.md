# Handoff Note — `MAP-20` (Chisipite & Glen Lorne District)

- **Agent:** `gemini`
- **Branch:** `agent/gemini/MAP-20`
- **Status:** Finished, verified (GLB headers/chunks/buffers + OSM JSON bbox/schema), ready for Godot smoke test & merge

## Built (Strictly Within `MAP_CONTRACT.md` & Blender-First Pipeline)
- `data/osm/chisipite_glen_lorne.json` — Real Harare coordinates (`"zone": "chisipite_glen_lorne"`, `"origin": [-17.8292, 31.0522]`, `"bbox": [-17.8050, -17.7520, 31.0950, 31.1680]`) covering Enterprise Road / ED Mnangagwa Way, Hindhead Avenue, Glen Helen Way, Drew Road, Arcturus Road North, and Chisipite Drive, plus Chisipite Shopping Centre, Chisipite Senior School, Glen Lorne Shopping Village, Rolfe Valley Shops, St Johns College, and Highlands North Club.
- `assets/blender/chisipite_glen_lorne/build_chisipite_landmarks.py` — Commented headless Blender (`bpy`) generator script exporting both hero `.glb` landmarks (`1 unit = 1 meter`, `+Y` up on glTF export, PBR Principled BSDF materials).
- `assets/blender/chisipite_glen_lorne/chisipite_courtyard_pavilion.glb` — Validated binary glTF 2.0 hero landmark (upscale Harare suburban shopping courtyard pavilion with terracotta hipped roof, timber-accent pergola beams, and Zimbabwe granite planters; 4 PBR materials).
- `assets/blender/chisipite_glen_lorne/glen_lorne_estate_gatehouse.glb` — Validated binary glTF 2.0 hero landmark (granite-clad ridge estate gatehouse with security boom arch and pitched charcoal tile roof; 3 PBR materials).
- `scenes/zones/chisipite_glen_lorne/chisipite_glen_lorne.tscn` — Native `ZoneRoot` scene wired to `res://scripts/map/zone_root.gd` and `res://scenes/world/generic_shop_interior.tscn` with 4 enterable landmarks (Chisipite Shopping Centre, Glen Lorne Shopping Village, Rolfe Valley Shops, Highlands North Club) and child `ChisipiteGlenLorneDressing`.
- `scenes/zones/chisipite_glen_lorne/chisipite_glen_lorne_dressing.gd` — Commented Godot 4.3 script instancing both `.glb` landmarks via `HarareGeo.to_world(lat, lon)` with Layer 1 `StaticBody3D` collision, `visibility_range_end = 900.0`, and `"harare_streetlights"` along Enterprise Road / ED Mnangagwa Way, Hindhead Avenue, and Glen Helen Way.
- `HANDOFFS/gemini_map20.md` — This handoff note.

## Regenerate in Blender (Optional Artist Sculpt/Edit Pass)
```bash
blender --background --python assets/blender/chisipite_glen_lorne/build_chisipite_landmarks.py
```

## Verification Commands for Integrator (Godot 4.3 Headless)
```bash
$GODOT --headless --path . --import
$GODOT --headless --path . res://tests/zone_smoke_tests.tscn
$GODOT --headless --path . res://tests/core_tests.tscn
```
