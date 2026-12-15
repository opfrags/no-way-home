# Handoff Note — `MAP-15` (Belvedere & Warren Park District)

- **Agent:** `gemini`
- **Branch:** `agent/gemini/MAP-15`
- **Status:** Finished, verified (GLB headers/buffers + JSON schema/bbox), ready for Godot smoke test & merge

## Built (Strictly Within `MAP_CONTRACT.md` & Blender-First Pipeline)
- `data/osm/belvedere_warren_park.json` — Real Harare coordinates (`"zone": "belvedere_warren_park"`, `"origin": [-17.8292, 31.0522]`, `"bbox": [-17.8480, -17.8120, 30.9850, 31.0360]`) covering Bulawayo Road, Samora Machel Ave West, Bishop Gaul Ave, Kirkman Road, Warren Park Drive, and Princess Road, plus National Sports Stadium, Longcheng Plaza, Belvedere Technical Teachers College, Warren Park 1 Shopping Centre, Harare Institute of Technology, and Belvedere Square.
- `assets/blender/belvedere_warren_park/build_belvedere_landmarks.py` — Commented headless Blender (`bpy`) generator script exporting both hero `.glb` landmarks with PBR Principled BSDF materials (`1 unit = 1 meter`, `+Y` up).
- `assets/blender/belvedere_warren_park/national_sports_stadium_bowl.glb` — Verified glTF 2.0 binary hero landmark (elliptical terraced concrete bowl, canopy roof ribs, 4 corner floodlight pylons, 28 primitives, 4 PBR materials).
- `assets/blender/belvedere_warren_park/longcheng_plaza_arch.glb` — Verified glTF 2.0 binary hero landmark (two-tier pagoda-inspired commercial gateway pavilion with crimson columns and imperial gold trim, 17 primitives, 3 PBR materials).
- `scenes/zones/belvedere_warren_park/belvedere_warren_park.tscn` — Native `ZoneRoot` scene wired to `res://scripts/map/zone_root.gd` and `res://scenes/world/generic_shop_interior.tscn` with 4 enterable landmarks (Longcheng Plaza, Warren Park 1 Shopping Centre, Belvedere Square, National Sports Stadium) and child `BelvedereWarrenParkDressing`.
- `scenes/zones/belvedere_warren_park/belvedere_warren_park_dressing.gd` — Commented Godot 4.3 script instancing both `.glb` landmarks via `HarareGeo.to_world(lat, lon)` with Layer 1 `StaticBody3D` collision, `visibility_range_end = 900.0`, and `"harare_streetlights"` along Bulawayo Road / Samora Machel Ave West.

## Regenerate in Blender (Optional Artist Sculpt/Edit Pass)
```bash
blender --background --python assets/blender/belvedere_warren_park/build_belvedere_landmarks.py
```

## Verification Command for Integrator
```bash
$GODOT --headless --path . --import
$GODOT --headless --path . res://tests/zone_smoke_tests.tscn
$GODOT --headless --path . res://tests/core_tests.tscn
```
