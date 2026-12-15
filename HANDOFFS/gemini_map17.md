# Handoff Note — `MAP-17` (Hatfield & Cranborne District)

- **Agent:** `gemini`
- **Branch:** `agent/gemini/MAP-17`
- **Status:** Finished, verified (GLB headers/chunks/buffers + OSM JSON bbox/schema), ready for Godot smoke test & merge

## Built (Strictly Within `MAP_CONTRACT.md` & Blender-First Pipeline)
- `data/osm/hatfield_cranborne.json` — Real Harare coordinates (`"zone": "hatfield_cranborne"`, `"origin": [-17.8292, 31.0522]`, `"bbox": [-17.8960, -17.8380, 31.0580, 31.1120]`) covering Chiremba Road, Seke Road North, Airport Road North, Kilwinning Road, Northway, and St Patricks Road, plus Kilwinning Shopping Centre, Braeside Shopping Centre, Cranborne Boys High School, Queensdale Shopping Centre, Hatfield Police Station, and Hillside Park Sports Club.
- `assets/blender/hatfield_cranborne/build_hatfield_landmarks.py` — Commented headless Blender (`bpy`) generator script exporting both hero `.glb` landmarks (`1 unit = 1 meter`, `+Y` up on glTF export, PBR Principled BSDF materials).
- `assets/blender/hatfield_cranborne/kilwinning_market_canopy.glb` — Validated binary glTF 2.0 hero landmark (Harare peri-urban steel-truss open-air market canopy with corrugated roof ribs, concrete vendor plinths, and ochre corner pillars; 4 PBR materials).
- `assets/blender/hatfield_cranborne/cranborne_clock_monument.glb` — Validated binary glTF 2.0 hero landmark (stone-clad roundabout clock tower monument with stepped granite base and brass clock faces; 3 PBR materials).
- `scenes/zones/hatfield_cranborne/hatfield_cranborne.tscn` — Native `ZoneRoot` scene wired to `res://scripts/map/zone_root.gd` and `res://scenes/world/generic_shop_interior.tscn` with 4 enterable landmarks (Kilwinning Shopping Centre, Braeside Shopping Centre, Queensdale Shopping Centre, Hatfield Police Station) and child `HatfieldCranborneDressing`.
- `scenes/zones/hatfield_cranborne/hatfield_cranborne_dressing.gd` — Commented Godot 4.3 script instancing both `.glb` landmarks via `HarareGeo.to_world(lat, lon)` with Layer 1 `StaticBody3D` collision, `visibility_range_end = 900.0`, and `"harare_streetlights"` along Chiremba Road and Kilwinning Road.
- `HANDOFFS/gemini_map17.md` — This handoff note.

## Regenerate in Blender (Optional Artist Sculpt/Edit Pass)
```bash
blender --background --python assets/blender/hatfield_cranborne/build_hatfield_landmarks.py
```

## Verification Commands for Integrator (Godot 4.3 Headless)
```bash
$GODOT --headless --path . --import
$GODOT --headless --path . res://tests/zone_smoke_tests.tscn
$GODOT --headless --path . res://tests/core_tests.tscn
```
