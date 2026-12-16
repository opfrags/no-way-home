# Handoff — MAP-46 Central Harare / First Street Frontages (`gemini-cbd-frontages`)

- **Owner / Lane:** `gemini-cbd-frontages` (`MAP-46` — Build Central Harare / First Street Frontages)
- **Branch:** `agent/gemini-cbd-frontages/MAP-46` (isolated worktree `/tmp/wt_map46`, baseline `origin/main` `1b2d3ebe2fdf7b4a88041853978802386a708c6b`)
- **Scope Compliance:** Strictly within `scenes/zones/central_harare/frontages/cbd_frontages_dressing.gd`, `docs/zones/MAP46_CBD_FRONTAGES_MANIFEST.md`, and `HANDOFFS/gemini_cbd_frontages_map46.md`. Zero edits to `scripts/map/`, `TASKS.md`, `TASK_LOCKS.json`, `tests/`, or `cbd_frontages.tscn` enterable claims (`MAP-28` / `#41` preserved intact).

## 1. Key Audit Findings & Fixes

1. **World-Space Drift Fixed (`top_level = true`):** `ZoneBuilder.build_into()` moves `CBDFrontages` to `zone_center_world = (+31.79, 0.00, -961.99)` after child `_ready()`, which previously shifted all `CBDFrontagesDressing` landmarks and lamps **962 m north** of true `HarareGeo` world coordinates. Locking `CBDFrontagesDressing` with `top_level = true` and `global_transform = Transform3D.IDENTITY` anchors every asset to exact 1:1 `HarareGeo` metres.
2. **Hero GLB Alignment & Walkable Collision:**
   - `first_street_mall_canopy.glb` (`3.18 MB`, `29,644` tris, pure-core glTF, `21.79 × 10.10 × 51.00 m`) re-anchored from `(-17.8292, 31.0493)` at `yaw = 90°` to `(-17.82923, 31.04948)` (`-288.24, 0.00, +3.32`) at `yaw = +14.1°` to match First Street Mall's real OSM bearing, with twin outer arcade colliders (`x = ±9.6 m`) so the central 16.8 m promenade is walkable.
   - `africa_unity_square_fountain.glb` (`3.08 MB`, `21,692` tris, pure-core glTF, `35.0 × 7.8 × 35.0 m`) aligned to `yaw = +14.1°` at `(-17.8295, 31.0525)` (`+31.79, 0.00, +33.17`) with central basin collider (`10 × 5.2 × 10 m`) leaving the paved square walkable.
3. **Street-Level Realism Upgrade:** Built ACES-calibrated interlocking terracotta/granite mall paving (`124 × 18.4 m`), flanking east/west colonnade arcades (grounded terrazzo plinths, fluted pilasters, alpha-blended dark-bronze shopfronts with warm dusk interior glow, painted Harare fascia boards, cantilevered verandas), cast-iron threshold bollards with reflective amber bands, granite masonry planter beds with organic forked-trunk trees (18 varied leafy/jacaranda clusters), slatted teak benches, civic wayfinding plinth, and warm-amber streetlamps in `"harare_streetlights"`. Zero low-poly placeholders and zero static vehicles.
4. **OSM & Seam Accounting (`MAP-45` & `MAP-56`):**
   - `data/osm/cbd_frontages.json` covers `bbox = [-17.826, -17.815, 31.045, 31.060]` (`191` roads, `926` buildings, `117` 200 m cells), including Samora Machel Ave (`9` segs) and Kwame Nkrumah Ave (`1` seg), while First Street Mall (`2` segs), Nelson Mandela Ave (`5` segs), and Jason Moyo Ave (`4` segs) live in `cbd_core.json` (`MAP-45`).
   - Recorded exact cell overlaps: **84 cells** with `MAP-45` (`cbd_core.json`) and **17 cells** with `MAP-56` (`eastlea_milton_park.json`, currently a 6-road/6-building synthetic stub). Full manifest & coordinates in `docs/zones/MAP46_CBD_FRONTAGES_MANIFEST.md`.

## 2. Verification Receipt (Godot `4.3.stable.official.77dcf97d8`)

- `--headless --path /tmp/wt_map46 --import`: **Exit 0, 0 errors**
- `--headless --path /tmp/wt_map46 res://tests/core_tests.tscn`: **42/42 PASS (0 failures)**
- Visual review render (`xvfb-run` + `--rendering-driver opengl3`): `/tmp/out_map46/cbd_frontages_godot43_review.png`
  - **PASS:** First Street Mall Hero Canopy, First Street Mall Promenade & Colonnade Arcades (daylight + dusk), Africa Unity Square Fountain & Perimeter.
  - **HOLD:** Northern Avenues / Samora Machel cell deduplication (`MAP-40` cell ledger + `MAP-42` streaming + `MAP-56` OSM intake) and existing enterable claims (`MAP-28` / `#41`).

## 3. Next Steps for Integrator (`MAP-40` / `MAP-42` / `MAP-28`)

1. Freeze 200 m cell ownership between `MAP-45` (CBD Core) and `MAP-46` (First Street Frontages) in `MAP-40` so overlapping cells (`84` cells) are assigned once in `MAP-42`.
2. Re-check eastern (`X = +826.59 m`) and northern (`Z = -1,570.15 m`) seams once `MAP-56` replaces its synthetic stub.
3. Resolve the 4 existing `cbd_frontages.tscn` enterable building name matches under `MAP-28` / issue `#41`.
