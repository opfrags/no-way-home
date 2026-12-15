# Handoff Note — `MAP-19` (Kuwadzana & Dzivarasekwa District)

- **Agent:** `gemini`
- **Branch:** `agent/gemini/MAP-19`
- **Status:** Finished, verified (GLB headers/buffers + JSON schema/bbox), ready for Godot smoke test & merge

## Built (Strictly Within `MAP_CONTRACT.md` & Blender-First Pipeline)
- `data/osm/kuwadzana_dzivarasekwa.json` — Real Harare coordinates (`"zone": "kuwadzana_dzivarasekwa"`, `"origin": [-17.8292, 31.0522]`, `"bbox": [-17.8550, -17.7880, 30.9150, 30.9820]`) covering Bulawayo Road West, Kirkman Road West, Kuwadzana Way, Dzivarasekwa Road, Crowborough Way, and 1st Avenue Kuwadzana, plus Kuwadzana 2 Shopping Centre, Kuwadzana 5 Shopping Centre, Dzivarasekwa Stadium, Dzivarasekwa Police Station, Kuwadzana Polyclinic, and Crowborough North Shops.
- `assets/blender/kuwadzana_dzivarasekwa/build_kuwadzana_landmarks.py` — Commented headless Blender (`bpy`) generator script exporting both hero `.glb` landmarks with PBR Principled BSDF materials (`1 unit = 1 meter`, `+Y` up).
- `assets/blender/kuwadzana_dzivarasekwa/kuwadzana_terminus_canopy.glb` — Verified glTF 2.0 binary hero landmark (83444 bytes, 4 PBR materials: concrete boarding islands, galvanized steel truss canopy, corrugated IBR roofing bays, safety-yellow kerbs/dividers).
- `assets/blender/kuwadzana_dzivarasekwa/dzivarasekwa_clock_plaza.glb` — Verified glTF 2.0 binary hero landmark (30048 bytes, 3 PBR materials: stepped Zimbabwe face-brick plinth, limestone civic pillar, polished brass dial housing & spire).
- `scenes/zones/kuwadzana_dzivarasekwa/kuwadzana_dzivarasekwa.tscn` — Native `ZoneRoot` scene wired to `res://scripts/map/zone_root.gd` and `res://scenes/world/generic_shop_interior.tscn` with 4 enterable landmarks (Kuwadzana 2 Shopping Centre, Kuwadzana 5 Shopping Centre, Crowborough North Shops, Dzivarasekwa Police Station) and child `KuwadzanaDzivarasekwaDressing`.
- `scenes/zones/kuwadzana_dzivarasekwa/kuwadzana_dzivarasekwa_dressing.gd` — Commented Godot 4.3 script instancing both `.glb` landmarks via `HarareGeo.to_world(lat, lon)` with Layer 1 `StaticBody3D` collision, `visibility_range_end = 900.0`, and `"harare_streetlights"` along Bulawayo Road West & Dzivarasekwa Road.

## Regenerate in Blender (Optional Artist Sculpt/Edit Pass)
```bash
blender --background --python assets/blender/kuwadzana_dzivarasekwa/build_kuwadzana_landmarks.py
```

## Verification Command for Integrator
```bash
$GODOT --headless --path . --import
$GODOT --headless --path . res://tests/zone_smoke_tests.tscn
$GODOT --headless --path . res://tests/core_tests.tscn
```
