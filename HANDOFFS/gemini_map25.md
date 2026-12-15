# Handoff Note — `MAP-25` (Vainona, Pomona & Mount Hampden Corridor)

- **Agent:** `gemini`
- **Branch:** `agent/gemini/MAP-25`
- **Status:** Finished, verified (GLB headers/chunks/buffers + OSM JSON bbox/schema), ready for Godot smoke test & merge

## Built (Strictly Within `MAP_CONTRACT.md` & Blender-First Pipeline)
- `data/osm/vainona_pomona.json` — Real Harare coordinates (`"zone": "vainona_pomona"`, `"origin": [-17.8292, 31.0522]`, `"bbox": [-17.7750, -17.7150, 31.0280, 31.0950]`) covering Borrowdale Road North, Alpes Road, Harare Drive North, Campbell Avenue, Pomona Road, and Alpes-Mount Hampden Link, plus Pomona Farmers Market, Vainona Shopping Centre, Groombridge North Plaza, Pomona Industrial Park, Vainona High School, and New Parliament Corridor Gate.
- `assets/blender/vainona_pomona/build_vainona_landmarks.py` — Commented headless Blender (`bpy`) generator script exporting both hero `.glb` landmarks (`1 unit = 1m`, `+Y` up on glTF export, PBR Principled BSDF materials).
- `assets/blender/vainona_pomona/pomona_farmers_market.glb` — Validated binary glTF 2.0 hero landmark (open-timber and galvanized-steel farmers market hall with clerestory roof ridge and stone base walls; 4 PBR materials).
- `assets/blender/vainona_pomona/vainona_civic_rotunda.glb` — Validated binary glTF 2.0 hero landmark (octagonal sandstone-and-bronze civic rotunda pavilion with domed roof cap; 3 PBR materials).
- `scenes/zones/vainona_pomona/vainona_pomona.tscn` — Native `ZoneRoot` scene wired to `res://scripts/map/zone_root.gd` and `res://scenes/world/generic_shop_interior.tscn` with 4 enterable landmarks (Pomona Farmers Market, Vainona Shopping Centre, Groombridge North Plaza, Pomona Industrial Park) and child `VainonaPomonaDressing`.
- `scenes/zones/vainona_pomona/vainona_pomona_dressing.gd` — Commented Godot 4.3 script instancing both `.glb` landmarks via `HarareGeo.to_world(lat, lon)` with Layer 1 `StaticBody3D` collision, `visibility_range_end = 900.0`, and `"harare_streetlights"` along Borrowdale Road North, Alpes Road, Harare Drive North, and Pomona Road.
- `HANDOFFS/gemini_map25.md` — This handoff note.

## Regenerate in Blender (Optional Artist Sculpt/Edit Pass)
```bash
blender --background --python assets/blender/vainona_pomona/build_vainona_landmarks.py
```

## Verification Commands for Integrator (Godot 4.3 Headless)
```bash
$GODOT --headless --path . --import
$GODOT --headless --path . res://tests/zone_smoke_tests.tscn
$GODOT --headless --path . res://tests/core_tests.tscn
```
