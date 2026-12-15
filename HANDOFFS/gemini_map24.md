# Handoff Note — `MAP-24` (Eastlea, Milton Park & Avenues District)

- **Agent:** `gemini`
- **Branch:** `agent/gemini/MAP-24`
- **Status:** Finished, verified (GLB headers/chunks/buffers + OSM JSON bbox/schema), ready for Godot smoke test & merge

## Built (Strictly Within `MAP_CONTRACT.md` & Blender-First Pipeline)
- `data/osm/eastlea_milton_park.json` — Real Harare coordinates (`"zone": "eastlea_milton_park"`, `"origin": [-17.8292, 31.0522]`, `"bbox": [-17.8350, -17.8020, 31.0280, 31.0880]`) covering Samora Machel Avenue East, Josiah Tongogara Avenue, Mazowe Street, Herbert Chitepo Avenue, Rekayi Tangwena Avenue, and Enterprise Road South, plus Parirenyatwa Group of Hospitals, Harare Sports Club, Eastlea Shopping Centre, Milton Park Medical Centre, Avenues Clinic, and Royal Harare Golf Clubhouse.
- `assets/blender/eastlea_milton_park/build_eastlea_landmarks.py` — Commented headless Blender (`bpy`) generator script exporting both hero `.glb` landmarks (`1 unit = 1m`, `+Y` up on glTF export, PBR Principled BSDF materials).
- `assets/blender/eastlea_milton_park/harare_sports_club_pavilion.glb` — Validated binary glTF 2.0 hero landmark (classic brick-and-white colonial cricket pavilion with twin gable roofs, elevated viewing balcony, and green awning trim; 4 PBR materials).
- `assets/blender/eastlea_milton_park/parirenyatwa_canopy.glb` — Validated binary glTF 2.0 hero landmark (hospital main drop-off cantilevered canopy with ambulance bay pillars and illuminated red-cross signage fascia; 3 PBR materials).
- `scenes/zones/eastlea_milton_park/eastlea_milton_park.tscn` — Native `ZoneRoot` scene wired to `res://scripts/map/zone_root.gd` and `res://scenes/world/generic_shop_interior.tscn` with 4 enterable landmarks (Eastlea Shopping Centre, Parirenyatwa Group of Hospitals, Harare Sports Club, Avenues Clinic) and child `EastleaMiltonParkDressing`.
- `scenes/zones/eastlea_milton_park/eastlea_milton_park_dressing.gd` — Commented Godot 4.3 script instancing both `.glb` landmarks via `HarareGeo.to_world(lat, lon)` with Layer 1 `StaticBody3D` collision, `visibility_range_end = 900.0`, and `"harare_streetlights"` along Samora Machel Avenue East, Josiah Tongogara Avenue, Mazowe Street, and Enterprise Road South.
- `HANDOFFS/gemini_map24.md` — This handoff note.

## Regenerate in Blender (Optional Artist Sculpt/Edit Pass)
```bash
blender --background --python assets/blender/eastlea_milton_park/build_eastlea_landmarks.py
```

## Verification Commands for Integrator (Godot 4.3 Headless)
```bash
$GODOT --headless --path . --import
$GODOT --headless --path . res://tests/zone_smoke_tests.tscn
$GODOT --headless --path . res://tests/core_tests.tscn
```
