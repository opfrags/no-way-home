# Handoff Note — `MAP-26` (Blender GLB Upgrades for `MAP-12` & `MAP-13` + Unified Full Harare World Manifest)

- **Agent:** `gemini-map26`
- **Branch:** `agent/gemini/MAP-26` (based on `8672c1ced20bbeeb92949dbb50d399a07c345669`)
- **Status:** Complete, GLB binaries validated (`glTF` v2 magic/length/JSON/BIN chunks), ready for Godot headless import & merge.

## Summary of Deliverables (9 Files)

### 1. `MAP-12` Avondale & Mount Pleasant — Blender Hero Landmark Upgrade
- `assets/blender/avondale_mount_pleasant/build_avondale_landmarks.py` — Commented headless Blender (`bpy`) generator script creating both hero landmarks at 1:1 metre scale (`+Y` up on glTF export, Principled BSDF PBR materials).
- `assets/blender/avondale_mount_pleasant/avondale_clock_pavilion.glb` — Validated binary glTF 2.0 hero landmark (`36,664` bytes, `glTF` v2, **4 PBR materials**: `AvondaleStuccoCream`, `TerracottaTileRoof`, `JacarandaBronzeTrim`, `ClockDialIvory`; `1,122` vertices, `550` triangles).
- `assets/blender/avondale_mount_pleasant/uz_great_hall.glb` — Validated binary glTF 2.0 hero landmark for the University of Zimbabwe Great Hall colonnade & 3-tier copper-patina ceremonial roof (`28,824` bytes, `glTF` v2, **4 PBR materials**: `UZGranitePlinth`, `UZBrutalistConcrete`, `UZCopperRoof`, `UZGlazingBronze`; `858` vertices, `428` triangles).

### 2. `MAP-13` Greendale & Msasa — Blender Hero Landmark Upgrade
- `assets/blender/greendale_msasa/build_greendale_landmarks.py` — Commented headless Blender (`bpy`) generator script creating both hero landmarks at 1:1 metre scale.
- `assets/blender/greendale_msasa/kamfinsa_arcade.glb` — Validated binary glTF 2.0 hero landmark for the Kamfinsa Shopping Arcade verandah & stepped parapet (`16,580` bytes, `glTF` v2, **4 PBR materials**: `KamfinsaCreamPlaster`, `MsasaRedBrick`, `IBRCharcoalRoof`, `ShopfrontGlass`; `450` vertices, `224` triangles).
- `assets/blender/greendale_msasa/msasa_gantry_crane.glb` — Validated binary glTF 2.0 hero landmark for the Msasa steel industrial container gantry crane with suspended 20-ft ISO container (`48,256` bytes, `glTF` v2, **3 PBR materials**: `IndustrialSafetyYellow`, `GalvanizedSteelDark`, `ContainerOxideRed`; `1,568` vertices, `680` triangles).

### 3. Unified Full Harare World Manifest & Completion Index
- `scripts/world/environment/harare_full_map_manifest.gd` — Commented Godot 4.3 `HarareFullMapManifest` (`class_name HarareFullMapManifest`) listing all 14 Gemini Harare district `.tscn` paths (`MAP-12`..`MAP-25`), their `HarareGeo.to_world()` centers, bounding boxes, and Blender `.glb` hero landmark paths, plus reserved streaming slots for Hermes's `MAP-01`–`MAP-10` districts and `HarareFullMapManifest.register_all_zones(streamer)` to populate `HarareZoneStreamer` automatically.
- `docs/HARARE_MAP_COMPLETION_INDEX.md` — Complete directory of `MAP-01`–`MAP-26` covering owners, bounding boxes, centers, enterable landmarks, Blender `.glb` assets, and verification commands.
- `HANDOFFS/gemini_map26.md` — This handoff note.

## Contract Compliance (`MAP_CONTRACT.md`)
- Strictly adhered to Blender-first glTF 2.0 pipeline (no third-party assets).
- Did **not** modify `scripts/map/**`, `scripts/player/**`, `tests/**`, `project.godot`, or any `MAP-01`–`MAP-10` Hermes folder.
- All world coordinates in `HarareFullMapManifest` route exclusively through `HarareGeo.to_world(lat, lon)`.

## Verification Commands
```bash
blender --background --python assets/blender/avondale_mount_pleasant/build_avondale_landmarks.py
blender --background --python assets/blender/greendale_msasa/build_greendale_landmarks.py
$GODOT --headless --path . --import
$GODOT --headless --path . res://tests/zone_smoke_tests.tscn
$GODOT --headless --path . res://tests/core_tests.tscn
```
